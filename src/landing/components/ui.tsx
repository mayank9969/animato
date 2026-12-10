import { useEffect, useRef, useState, type AnchorHTMLAttributes, type ButtonHTMLAttributes, type ReactNode } from "react";
import { cn } from "../utils/cn";
import { Icon } from "./Icon";

export function Container({ className, children }: { className?: string; children: ReactNode }) {
  return <div className={cn("mx-auto w-full max-w-[1200px] px-5 sm:px-8", className)}>{children}</div>;
}

export function LogoMark({ size = 28 }: { size?: number }) {
  return (
    <svg width={size} height={size} viewBox="0 0 32 32" aria-hidden="true">
      <rect width="32" height="32" rx="8" fill="#4055E8" />
      <path d="M9 8h7a8 8 0 010 16H9z" fill="#fff" />
      <circle cx="16.5" cy="16" r="3" fill="#4055E8" />
    </svg>
  );
}

export function Logo({ className }: { className?: string }) {
  return (
    <span className={cn("inline-flex items-center gap-2.5 text-[19px] font-bold tracking-tight text-ink", className)}>
      <LogoMark />
      Draftly
    </span>
  );
}

type Variant = "primary" | "secondary" | "dark" | "light";
const variants: Record<Variant, string> = {
  primary: "bg-cobalt text-white hover:bg-cobalt-dark border border-transparent",
  secondary: "bg-white text-ink border border-line hover:border-ink/30 hover:bg-white",
  dark: "bg-ink text-white border border-transparent hover:bg-black",
  light: "bg-white text-ink border border-transparent hover:bg-mist",
};

type BtnProps = {
  variant?: Variant;
  size?: "md" | "lg";
  arrow?: boolean;
  className?: string;
  children: ReactNode;
} & (({ href: string } & AnchorHTMLAttributes<HTMLAnchorElement>) | ({ href?: undefined } & ButtonHTMLAttributes<HTMLButtonElement>));

export function Button({ variant = "primary", size = "md", arrow, className, children, ...rest }: BtnProps) {
  const cls = cn(
    "group inline-flex shrink-0 items-center justify-center gap-2 rounded-lg font-medium whitespace-nowrap transition-all duration-200 active:translate-y-px",
    size === "md" ? "h-10 px-4 text-sm" : "h-12 px-6 text-[15px]",
    variants[variant],
    className
  );
  const inner = (
    <>
      {children}
      {arrow && <Icon name="arrow" size={16} className="transition-transform duration-200 group-hover:translate-x-0.5" />}
    </>
  );
  if ("href" in rest && rest.href !== undefined) {
    const { href, ...a } = rest as AnchorHTMLAttributes<HTMLAnchorElement> & { href: string };
    return (
      <a href={href} className={cls} {...a}>
        {inner}
      </a>
    );
  }
  return (
    <button type="button" className={cls} {...(rest as ButtonHTMLAttributes<HTMLButtonElement>)}>
      {inner}
    </button>
  );
}

export function Reveal({ children, delay = 0, className }: { children: ReactNode; delay?: number; className?: string }) {
  const ref = useRef<HTMLDivElement>(null);
  const [shown, setShown] = useState(false);
  useEffect(() => {
    const el = ref.current;
    if (!el) return;
    if (typeof IntersectionObserver === "undefined") {
      const frame = requestAnimationFrame(() => setShown(true));
      return () => cancelAnimationFrame(frame);
    }
    const io = new IntersectionObserver(
      ([e]) => {
        if (e.isIntersecting) {
          setShown(true);
          io.disconnect();
        }
      },
      { threshold: 0.12, rootMargin: "0px 0px -40px 0px" }
    );
    io.observe(el);
    return () => io.disconnect();
  }, []);
  return (
    <div ref={ref} className={cn("reveal", shown && "is-visible", className)} style={{ ["--reveal-delay" as string]: `${delay}ms` }}>
      {children}
    </div>
  );
}

export function Eyebrow({ children, className }: { children: ReactNode; className?: string }) {
  return (
    <p className={cn("flex items-center gap-2.5 text-xs font-medium uppercase tracking-[0.14em] text-slate", className)}>
      <span className="h-1.5 w-1.5 rounded-full bg-cobalt" />
      {children}
    </p>
  );
}

export function SectionHeader({
  eyebrow,
  title,
  text,
  className,
}: {
  eyebrow?: string;
  title: ReactNode;
  text?: ReactNode;
  className?: string;
}) {
  return (
    <div className={cn("max-w-[720px]", className)}>
      {eyebrow && <Eyebrow className="mb-5">{eyebrow}</Eyebrow>}
      <h2 className="text-[32px] font-semibold leading-[1.1] tracking-[-0.025em] text-ink sm:text-[44px]">{title}</h2>
      {text && <p className="mt-5 max-w-[560px] text-base leading-relaxed text-slate sm:text-lg">{text}</p>}
    </div>
  );
}
