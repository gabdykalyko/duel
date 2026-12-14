// Where the Rails API lives. EXPO_PUBLIC_API_BASE wins (for prod builds).
// Default to localhost:3030 (works for web target + same-machine simulator).
export const API_BASE = process.env.EXPO_PUBLIC_API_BASE || "http://localhost:3030"
