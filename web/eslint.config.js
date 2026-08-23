import js from '@eslint/js'
import globals from 'globals'
import reactHooks from 'eslint-plugin-react-hooks'
import reactRefresh from 'eslint-plugin-react-refresh'
import tseslint from 'typescript-eslint'
import { defineConfig, globalIgnores } from 'eslint/config'

export default defineConfig([
  globalIgnores(['dist']),
  {
    files: ['**/*.{ts,tsx}'],
    extends: [
      js.configs.recommended,
      tseslint.configs.recommended,
      reactHooks.configs.flat.recommended,
      reactRefresh.configs.vite,
    ],
    languageOptions: {
      globals: globals.browser,
    },
    rules: {
      // eslint-plugin-react-hooks v6 ships React Compiler rules that flag
      // patterns which work correctly but would let the compiler optimise
      // better. They are advice, not bugs, so they warn instead of failing the
      // build — otherwise CI is red on arrival and nobody reads it.
      //
      // Worth working through when touching these files:
      //   set-state-in-effect  — setLoading(true) before a fetch, 5 places
      //   static-components    — components defined inside MePage's render
      //   purity               — Date.now() during render in NotificationBell
      'react-hooks/set-state-in-effect': 'warn',
      'react-hooks/static-components': 'warn',
      'react-hooks/purity': 'warn',
      'react-refresh/only-export-components': 'warn',
    },
  },
])
