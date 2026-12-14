// Generated from design/tokens.json by scripts/build-tokens.mjs — do not edit.
export const palette = {
  "light": {
    "bg": "#FBF7F1",
    "surface": "#FFFFFF",
    "surface2": "#F3ECE3",
    "line": "#E4D9CC",
    "text": "#17120E",
    "muted": "#62574D",
    "ball": "#D6F33B",
    "ballInk": "#0B0E13",
    "win": "#3B6E00",
    "hot": "#FF6A2B",
    "hotInk": "#0B0E13",
    "hotText": "#B83A08",
    "loss": "#C81E32",
    "lossSoft": "#FCE8EA",
    "ballSoft": "#F1F9C8",
    "hotSoft": "#FFE9DE",
    "tabbar": "#FFFFFF"
  },
  "dark": {
    "bg": "#0B0E13",
    "surface": "#141921",
    "surface2": "#1B222C",
    "line": "#262E3A",
    "text": "#F2F4F7",
    "muted": "#8C95A5",
    "ball": "#D6F33B",
    "ballInk": "#0B0E13",
    "win": "#D6F33B",
    "hot": "#FF6A2B",
    "hotInk": "#0B0E13",
    "hotText": "#FF7A40",
    "loss": "#FF4D5E",
    "lossSoft": "#3A1C22",
    "ballSoft": "#232B12",
    "hotSoft": "#33200F",
    "tabbar": "#0E1218"
  }
} as const

export type Palette = { [K in keyof typeof palette.light]: string }

export const radius = {
  "sm": 8,
  "md": 12,
  "lg": 18,
  "xl": 24,
  "pill": 999
} as const

export const space = {
  "1": 4,
  "2": 8,
  "3": 12,
  "4": 16,
  "5": 20,
  "6": 24,
  "8": 32
} as const

export const typeScale = {
  "hero": 56,
  "h1": 26,
  "h2": 20,
  "numLg": 22,
  "num": 18,
  "body": 15,
  "small": 13,
  "caption": 11
} as const
