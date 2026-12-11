# Worker examples

Workers are serverless HTTP handlers that run on the edge — a standard `fetch(request, env)` entrypoint built on `@cargo-ai/worker-sdk`. The `blank` template ships an automatic OpenAPI 3.1 spec at `/openapi.json` and Swagger UI at `/docs`.

## Scaffold → create → deploy → promote (end to end)

```bash
# 1. Scaffold a local worker project
cargo-ai hosting worker init ./my-api --list-templates
cargo-ai hosting worker init ./my-api --template blank --name "My API"

# 2. Create the workspace slot. --slug is unique per workspace; the host adds a workspace suffix.
cargo-ai hosting worker create --name "My API" --slug my-api
# → { "worker": { "uuid": "<worker-uuid>", "slug": "my-api", "url": "https://my-api-1a2b3c4d.worker.getcargo.run", ... } }

# 2b. (only if the worker calls the Cargo API) give it a token — see "Env vars and the API token" below

# 3. Build & upload (source = package root). The backend bundles the entrypoint.
cargo-ai hosting deployment create --worker-uuid <worker-uuid> --source ./my-api
# → { "deployment": { "uuid": "<deployment-uuid>", "status": "...", ... }, "stats": { "fileCount": n } }

# 4. Poll until the build is terminal
cargo-ai hosting deployment get <deployment-uuid>

# 5. Promote to go live
cargo-ai hosting deployment promote --uuid <deployment-uuid>

# 6. Confirm what's live, then hit it
cargo-ai hosting deployment get-promoted --worker-uuid <worker-uuid>
curl "$(cargo-ai hosting worker get <worker-uuid> | jq -r .worker.url)/openapi.json"
```

## List and inspect

```bash
cargo-ai hosting worker list                       # all workers
cargo-ai hosting worker list --folder-uuid <uuid>  # only workers in one folder
cargo-ai hosting worker get <worker-uuid>          # one worker's details + URL
```

## Templates

```bash
cargo-ai hosting worker init ./tmp --list-templates
```

- **`blank`** — edge worker on `@cargo-ai/worker-sdk` with automatic OpenAPI 3.1 spec at `/openapi.json` and Swagger UI at `/docs`.
- **`custom-integration`** — a Cargo Custom Integration worker: manifest / actions / extractors / autocompletes / dynamic schemas, also with `/openapi.json`. Use this when you're building an integration the rest of Cargo can call as a connector action.

## Rename, move, remove

```bash
cargo-ai hosting worker update --uuid <worker-uuid> --name "Renamed Worker"
cargo-ai hosting worker update --uuid <worker-uuid> --folder-uuid <folder-uuid>
cargo-ai hosting worker update --uuid <worker-uuid> --folder-uuid null   # back to root
cargo-ai hosting worker remove <worker-uuid>                            # also removes its deployments
```

## Env vars and the API token

`createCargoApi(c.env)` needs a `CARGO_API_TOKEN`, and Cargo does not inject one unless the worker runs as a service user (`hosting worker update --uuid <worker-uuid> --run-as-user-uuid <service-user-uuid>`). Otherwise mint a token, then store it as a **secret** env var **before** deploying:

```bash
cargo-ai workspaceManagement token create --name "worker: my-api"      # value shown once
export CARGO_API_TOKEN=<token value>

# Option A — workspace-wide: every worker in the workspace inherits it (secret entries never reach apps)
cargo-ai workspaceManagement envVar create --key CARGO_API_TOKEN --secret

# Option B — this worker only (overrides a workspace entry of the same key)
cargo-ai hosting worker env set --worker-uuid <worker-uuid> --key CARGO_API_TOKEN --secret   # --value omitted: read from $CARGO_API_TOKEN
cargo-ai hosting worker env list --worker-uuid <worker-uuid>                                 # secret values come back as null
```

In a project, Option B is `defineWorker("my-api", { path, env: { CARGO_API_TOKEN: secret("CARGO_API_TOKEN") } })`.

Then deploy and promote. Env vars are bound when a deployment is promoted, so **a variable added after the live deploy does nothing until the next `deployment create` + `promote`.**

The platform already binds `CARGO_API_URL`, `CARGO_WORKSPACE_UUID` and `CARGO_WORKER_UUID`. Don't set them yourself.

## Develop locally

```bash
cd ./my-api
npm install
export CARGO_API_TOKEN=<token value>     # c.env is empty locally; createCargoApi falls back to process.env
npm run dev                              # → http://localhost:8787  (docs: /docs, spec: /openapi.json)
```

`dev.ts` serves the same `src/index.ts` under Node with hot reload and is never deployed. Outbound allowlists and cron triggers only apply once deployed.

## Calling a worker from an app

An app and a worker live on different root domains (`*.app.getcargo.run` vs `*.worker.getcargo.run`), so the browser treats every call as **cross-origin**. CORS only decides which pages a browser lets read the response: the worker URL is public, and curl or any server calls it with no CORS check at all. So a worker that holds a Cargo token checks the caller on every route, and holds no more access than those routes need. Four pieces are needed.

**1. The worker answers CORS for the app's origin.** `hono` is already installed as a dependency of `@cargo-ai/worker-sdk`:

```ts
import { createWorker } from "@cargo-ai/worker-sdk";
import { cors } from "hono/cors";

const { app, openapi } = createWorker({ title: "my-api" });

app.use(
  "/api/*",
  cors({
    origin: ["https://my-app-1a2b3c4d.app.getcargo.run", "http://localhost:5173"],
    allowHeaders: ["content-type", "authorization"],
    allowMethods: ["GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"],
  }),
);
```

Register it **before** the routes it covers and before the caller check below, so preflight `OPTIONS` requests, which carry no credentials, are answered. List exact origins, taking the app's from `hosting app get <app-uuid>` → `url`, rather than `*`.

**2. The worker accepts only a signed-in member of its own workspace.** Register this after the CORS middleware and before the routes:

```ts
app.use("/api/*", async (c, next) => {
  // c.env is empty under `npm run dev`, so fall back to process.env there.
  const env = (key: string) => c.env[key] ?? globalThis.process?.env[key];
  const workspaceUuid = env("CARGO_WORKSPACE_UUID");
  const authorization = c.req.header("authorization");
  if (authorization?.startsWith("Bearer ") !== true) {
    return c.json({ errorMessage: "Sign in with Cargo." }, 401);
  }
  const res = await fetch(`${env("CARGO_API_URL")}/v1/workspaceManagement/workspaces/current`, {
    headers: { authorization, "selected-workspace-uuid": workspaceUuid ?? "" },
  });
  const body = res.ok ? ((await res.json()) as { workspace?: { uuid?: string } }) : undefined;
  if (workspaceUuid === undefined || body?.workspace?.uuid !== workspaceUuid) {
    return c.json({ errorMessage: "Not a member of this workspace." }, 403);
  }
  return next();
});
```

This is the request `@cargo-ai/app-sdk` makes to decide whether a signed-in user may open an app: Cargo answers 401 for someone outside the workspace. It admits any member whose role can read the workspace (every built-in role can), whether they call from this app, another app or with an API token. Comparing `workspace.uuid` matters because an API token is answered for the workspace it belongs to whatever the header names. Membership is the floor: a route that does something not every member may do checks that too before acting. Locally, export `CARGO_API_URL` and `CARGO_WORKSPACE_UUID` before `npm run dev`.

**3. The app sends the viewer's sign-in, to a worker URL from an env var.** An app built on `@cargo-ai/app-sdk` already signs the viewer in with Cargo; forward that token. It carries the viewer's own Cargo access, so send it only to your worker and never log the header. The worker URL comes from an env var, not a hardcoded global. An app's build receives every env var with a **public prefix** (`VITE_` for a Vite app; `NEXT_PUBLIC_`, `PUBLIC_` and the others work too), whether workspace-level or app-level (`POST /v1/hosting/env-vars` with `"kind":"app"`):

```bash
cargo-ai workspaceManagement envVar create --key VITE_MY_API_URL \
  --value "$(cargo-ai hosting worker get <worker-uuid> | jq -r .worker.url)"
```

```ts
import { useCargoAuthProvider } from "@cargo-ai/app-sdk";

const { getAccessToken } = useCargoAuthProvider(); // in a component under CargoRefineApp

// in an event handler or a react-query queryFn:
const res = await fetch(`${import.meta.env.VITE_MY_API_URL}/api/data`, {
  headers: { authorization: `Bearer ${await getAccessToken()}` },
});
```

Redeploy the app after setting it, because the value is baked into the build. App env vars can't be secret. The API rejects `isSecret` for apps, and secret workspace entries never reach an app build, because the bundle is public. That is exactly why the token stays in the worker.

**4. The worker runs as a service user with only what its routes need.** A token from `token create` carries every permission of the person who minted it, often an admin, and every caller who passes the check above acts with it. Give the worker a service user whose role allows only the actions its routes call (see `cargo-workspace-management` → Service users), then run the worker as it:

```bash
cargo-ai hosting worker update --uuid <worker-uuid> --run-as-user-uuid <service-user-uuid>
```

Cargo then binds a temporary `CARGO_API_TOKEN` for that user at each publish, unless the worker or workspace env already sets the key, so remove a minted one first. Deploy and promote for it to take effect.

## Logging errors

`createWorker()` ships each request's `console.*` output to the worker's logs, and an uncaught exception is logged with its stack. A route that **catches** and sanitizes must log first:

```ts
openapi.get("/api/data", GetData);   // …inside GetData.handle:
try {
  return c.json(await fetchData(createCargoApi(c.env)));
} catch (err) {
  console.error(err);                                        // → logs, with stack
  return c.json({ error: "The data provider is unavailable." }, 502);
}
```

Read them with `cargo-ai hosting worker logs list --worker-uuid <uuid> --levels error`, in the web app, or `POST /v1/hosting/logs/list` with `{"workerUuid":"<uuid>","levels":["error"]}`.

## App vs worker — when to use which

- **App** — you want a UI (dashboard, internal tool, data grid). Vite SPA, `app init`, `app env` prints `.env.local` for local dev.
- **Worker** — you want an HTTP endpoint with no UI (webhook receiver, API, custom integration backend). Edge `fetch` handler, `worker init`, `npm run dev` for local dev, runtime config from `c.env`.
- **Both** — a UI that needs server-side secrets. Keep the token in the worker, call it from the app with the viewer's sign-in, and set up CORS and the caller check as above.
