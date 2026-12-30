import createFetchClient from "openapi-fetch"
import createQueryClient from "openapi-react-query"
import { QueryClient } from "@tanstack/react-query"

import type { components, paths } from "./api/schema"
import { API_BASE } from "./config"
import { reportConnection } from "./connection"
import { authorizeRequest, FETCH_CREDENTIALS } from "./session"

// The generated API client (STANDARDS §8, docs/decisions.md "The API's
// contract is OpenAPI"): paths and types come from api/swagger/openapi.yaml
// through `npm run openapi` (lib/api/schema.d.ts), so no response type is
// written by hand. Screens read through TanStack Query:
//
//   const { data } = $api.useQuery("get", "/players", { params: { query: { standing: "ranked" } } })
//
// The credential is lib/session.ts, the same as the older
// axios client in lib/api.ts, which the screens leave one at a time.

export type Schemas = components["schemas"]

/** The JSON a path answers with on 200. */
export type Ok<P extends keyof paths, M extends keyof paths[P]> = paths[P][M] extends {
  responses: { 200: { content: { "application/json": infer T } } }
}
  ? T
  : never

export const fetchClient = createFetchClient<paths>({ baseUrl: API_BASE, credentials: FETCH_CREDENTIALS })

fetchClient.use({
  onRequest: ({ request }) => authorizeRequest(request),
  onResponse: () => { reportConnection(true) },
  onError: () => { reportConnection(false) },
})

export const $api = createQueryClient(fetchClient)

// Data from the server is cached briefly and refetched when a screen comes
// back into view; a screen that has to be fresh says so itself.
export const queryClient = new QueryClient({
  defaultOptions: {
    queries: { staleTime: 30_000, retry: 1 },
  },
})
