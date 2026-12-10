import { useEffect, useState } from "react";
import { cn } from "../utils/cn";
import { useApp } from "./AppProvider";
import { Icon } from "./Icon";
import { Button, Container, Logo } from "./ui";

const links = [
  { label: "Product", href: "#product" },
  { label: "Features", href: "#features" },
  { label: "Pricing", href: "#pricing" },
  { label: "Resources", href: "#faq" },
];

export function Nav() {
  const { openSignup, openLogin } = useApp();
  const [scrolled, setScrolled] = useState(false);
  const [open, setOpen] = useState(false);
  const [active, setActive] = useState("");

  useEffect(() => {
    const onScroll = () => {
      setScrolled(window.scrollY > 8);
      // simple scroll-spy: last section whose top has passed the header
      let current = "";
      for (const l of links) {
        const el = document.querySelector(l.href);
        if (el && el.getBoundingClientRect().top < 140) current = l.href;
      }
      // once past pricing's successor sections the highlight should stay logical
      setActive(current);
    };
    onScroll();
    window.addEventListener("scroll", onScroll, { passive: true });
    return () => window.removeEventListener("scroll", onScroll);
  }, []);

  useEffect(() => {
    if (!open) return;
    const onKey = (e: KeyboardEvent) => e.key === "Escape" && setOpen(false);
    const onResize = () => window.innerWidth >= 768 && setOpen(false);
    document.addEventListener("keydown", onKey);
    window.addEventListener("resize", onResize);
    document.body.style.overflow = "hidden";
    return () => {
      document.removeEventListener("keydown", onKey);
      window.removeEventListener("resize", onResize);
      document.body.style.overflow = "";
    };
  }, [open]);

  return (
    <header
      className={cn(
        "fixed inset-x-0 top-0 z-50 border-b transition-[background-color,border-color,backdrop-filter] duration-200",
        scrolled || open ? "border-line bg-paper/90 backdrop-blur-md" : "border-transparent bg-transparent"
      )}
    >
      <Container className="flex h-16 items-center justify-between">
        <a href="#top" aria-label="Draftly home" className="rounded-md">
          <Logo />
        </a>

        <nav aria-label="Primary" className="absolute left-1/2 hidden -translate-x-1/2 items-center gap-1 md:flex">
          {links.map((l) => (
            <a
              key={l.href}
              href={l.href}
              aria-current={active === l.href ? "true" : undefined}
              className={cn(
                "relative rounded-md px-3.5 py-2 text-sm font-medium transition-colors hover:text-ink",
                active === l.href ? "text-ink" : "text-slate"
              )}
            >
              {l.label}
              <span
                className={cn(
                  "absolute inset-x-3.5 -bottom-[1px] h-px origin-left bg-cobalt transition-transform duration-200",
                  active === l.href ? "scale-x-100" : "scale-x-0"
                )}
              />
            </a>
          ))}
        </nav>

        <div className="hidden items-center gap-2 md:flex">
          <button onClick={openLogin} className="rounded-md px-3.5 py-2 text-sm font-medium text-slate transition-colors hover:text-ink">
            Log in
          </button>
          <Button onClick={() => openSignup()}>Start for free</Button>
        </div>

        <button
          className="grid h-10 w-10 place-items-center rounded-lg border border-line bg-white md:hidden"
          aria-label={open ? "Close menu" : "Open menu"}
          aria-expanded={open}
          aria-controls="mobile-menu"
          onClick={() => setOpen((o) => !o)}
        >
          <span className="relative block h-4 w-[18px]" aria-hidden="true">
            <span className={cn("absolute left-0 h-[1.5px] w-full bg-ink transition-all duration-200", open ? "top-[7px] rotate-45" : "top-[2px]")} />
            <span className={cn("absolute left-0 top-[7px] h-[1.5px] w-full bg-ink transition-opacity duration-150", open && "opacity-0")} />
            <span className={cn("absolute left-0 h-[1.5px] w-full bg-ink transition-all duration-200", open ? "top-[7px] -rotate-45" : "top-[12px]")} />
          </span>
        </button>
      </Container>

      {/* Mobile menu */}
      <div
        id="mobile-menu"
        className={cn(
          "grid overflow-hidden border-line bg-paper transition-[grid-template-rows] duration-300 md:hidden",
          open ? "grid-rows-[1fr] border-t" : "grid-rows-[0fr]"
        )}
        aria-hidden={!open}
        inert={!open}
      >
        <div className="min-h-0">
          <Container className="flex h-[calc(100dvh-4rem)] flex-col pb-8 pt-4">
            <nav aria-label="Mobile" className="flex flex-col">
              {links.map((l) => (
                <a
                  key={l.href}
                  href={l.href}
                  onClick={() => setOpen(false)}
                  className="flex items-center justify-between border-b border-line py-4 text-xl font-medium tracking-tight"
                >
                  {l.label}
                  <Icon name="arrow" size={18} className="text-slate" />
                </a>
              ))}
            </nav>
            <div className="mt-auto flex flex-col gap-3">
              <Button
                variant="secondary"
                size="lg"
                className="w-full"
                onClick={() => {
                  setOpen(false);
                  openLogin();
                }}
              >
                Log in
              </Button>
              <Button
                size="lg"
                className="w-full"
                onClick={() => {
                  setOpen(false);
                  openSignup();
                }}
              >
                Start for free
              </Button>
            </div>
          </Container>
        </div>
      </div>
    </header>
  );
}
