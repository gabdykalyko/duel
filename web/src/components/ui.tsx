import type { ButtonHTMLAttributes, InputHTMLAttributes, TextareaHTMLAttributes } from "react"

export function Button({ className = "", variant = "primary", ...rest }: ButtonHTMLAttributes<HTMLButtonElement> & { variant?: "primary" | "ghost" | "danger" }) {
  const base = "px-4 py-2 rounded font-medium text-sm disabled:opacity-50 disabled:cursor-not-allowed transition"
  const styles = {
    primary: "bg-violet-600 hover:bg-violet-700 text-white",
    ghost: "bg-zinc-100 hover:bg-zinc-200 text-zinc-900 dark:bg-zinc-800 dark:hover:bg-zinc-700 dark:text-zinc-100",
    danger: "bg-red-600 hover:bg-red-700 text-white",
  }[variant]
  return <button className={`${base} ${styles} ${className}`} {...rest} />
}

export function Input({ label, error, className = "", ...rest }: InputHTMLAttributes<HTMLInputElement> & { label?: string; error?: string }) {
  return (
    <label className="block">
      {label && <span className="block text-sm font-medium mb-1 text-zinc-700 dark:text-zinc-300">{label}</span>}
      <input
        className={`w-full px-3 py-2 rounded border bg-white dark:bg-zinc-900 ${error ? "border-red-500" : "border-zinc-300 dark:border-zinc-700"} focus:outline-none focus:ring-2 focus:ring-violet-500 ${className}`}
        {...rest}
      />
      {error && <span className="block text-xs text-red-600 mt-1">{error}</span>}
    </label>
  )
}

export function Textarea({ label, ...rest }: TextareaHTMLAttributes<HTMLTextAreaElement> & { label?: string }) {
  return (
    <label className="block">
      {label && <span className="block text-sm font-medium mb-1 text-zinc-700 dark:text-zinc-300">{label}</span>}
      <textarea
        className="w-full px-3 py-2 rounded border bg-white dark:bg-zinc-900 border-zinc-300 dark:border-zinc-700 focus:outline-none focus:ring-2 focus:ring-violet-500"
        rows={3}
        {...rest}
      />
    </label>
  )
}

export function ErrorBanner({ message }: { message?: string | null }) {
  if (!message) return null
  return <div className="bg-red-50 dark:bg-red-950 border border-red-200 dark:border-red-900 text-red-700 dark:text-red-300 px-3 py-2 rounded text-sm">{message}</div>
}

export function Card({ children, className = "" }: { children: React.ReactNode; className?: string }) {
  return <div className={`bg-white dark:bg-zinc-900 border border-zinc-200 dark:border-zinc-800 rounded-lg p-5 ${className}`}>{children}</div>
}
