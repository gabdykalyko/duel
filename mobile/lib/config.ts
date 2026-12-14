// Where the Rails API lives (STANDARDS §8: EXPO_PUBLIC_API_URL in every
// project). The phone builds set it in eas.json; the web build in the Docker
// image sets "/api", the same origin it is served from (/app). Without it,
// localhost:3030 — the API in development, for the web target and a simulator
// on the same machine.
export const API_BASE = process.env.EXPO_PUBLIC_API_URL || "http://localhost:3030"
