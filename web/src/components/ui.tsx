import type { ButtonHTMLAttributes, InputHTMLAttributes, TextareaHTMLAttributes } from "react"

// The app's own kit, rebuilt on the shadcn tokens so the theme reaches every
// screen without rewriting each page. Same exports, same props — the shadcn
// components in components/ui/ are where these are headed.

export function Button({ className = "", variant = "primary", ...rest }: ButtonHTMLAttributes<HTMLButtonElement> & { variant?: "primary" | "ghost" | "outline" | "danger" }) {
  const base = "inline-flex items-center justify-center gap-1.5 h-9 px-4 rounded-lg font-medium text-sm transition-all outline-none focus-visible:ring-3 focus-visible:ring-ring/50 disabled:opacity-50 disabled:cursor-not-allowed"
  const styles = {
    primary: "bg-primary text-primary-foreground hover:bg-primary/90",
    ghost: "bg-secondary text-secondary-foreground hover:bg-secondary/80",
    outline: "border border-input bg-background hover:bg-secondary/60",
    danger: "bg-destructive/10 text-destructive hover:bg-destructive/20",
  }[variant]
  return <button className={`${base} ${styles} ${className}`} {...rest} />
}

export function Input({ label, error, className = "", ...rest }: InputHTMLAttributes<HTMLInputElement> & { label?: string; error?: string }) {
  return (
    <label className="block">
      {label && <span className="block text-sm font-medium mb-1.5">{label}</span>}
      <input
        className={`w-full h-9 px-3 rounded-lg border bg-background text-sm outline-none transition-all ${error ? "border-destructive" : "border-input"} focus-visible:ring-3 focus-visible:ring-ring/50 ${className}`}
        {...rest}
      />
      {error && <span className="block text-xs text-destructive mt-1">{error}</span>}
    </label>
  )
}

export function Textarea({ label, ...rest }: TextareaHTMLAttributes<HTMLTextAreaElement> & { label?: string }) {
  return (
    <label className="block">
      {label && <span className="block text-sm font-medium mb-1.5">{label}</span>}
      <textarea
        className="w-full px-3 py-2 rounded-lg border border-input bg-background text-sm outline-none transition-all focus-visible:ring-3 focus-visible:ring-ring/50"
        rows={3}
        {...rest}
      />
    </label>
  )
}

export function ErrorBanner({ message }: { message?: string | null }) {
  if (!message) return null
  return <div className="bg-destructive/10 text-destructive px-3 py-2 rounded-lg text-sm">{message}</div>
}

export function Card({ children, className = "" }: { children: React.ReactNode; className?: string }) {
  return <div className={`bg-card text-card-foreground rounded-xl ring-1 ring-foreground/10 p-4 ${className}`}>{children}</div>
}
