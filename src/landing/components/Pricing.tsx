import { useState } from "react";
import { cn } from "../utils/cn";
import { useApp } from "./AppProvider";
import { Icon } from "./Icon";
import { Button, Container, Reveal, SectionHeader } from "./ui";

const plans = [
  {
    name: "Free",
    blurb: "For trying Draftly on your first projects.",
    monthly: 0,
    yearly: 0,
    cta: "Get started",
    features: ["Up to 2 active projects", "Basic feedback collection", "Limited file sharing", "Client invitations", "Basic project dashboard"],
  },
  {
    name: "Pro",
    blurb: "For freelancers running projects every week.",
    monthly: 12,
    yearly: 10,
    cta: "Choose Pro",
    featured: true,
    features: ["Unlimited projects", "Visual feedback", "Advanced revision tracking", "File sharing", "Client approvals", "Project analytics"],
  },
  {
    name: "Studio",
    blurb: "For small teams collaborating with clients.",
    monthly: 29,
    yearly: 23,
    cta: "Choose Studio",
    features: ["Everything in Pro", "Team collaboration", "Multiple team members", "Shared workspace", "Advanced project management", "Priority support"],
  },
];

export function Pricing() {
  const { openSignup } = useApp();
  const [yearly, setYearly] = useState(false);

  return (
    <section id="pricing" className="border-t border-line py-20 sm:py-28">
      <Container>
        <div className="flex flex-col gap-8 md:flex-row md:items-end md:justify-between">
          <Reveal>
            <SectionHeader eyebrow="Pricing" title="Simple plans. Better collaboration." />
          </Reveal>
          <Reveal delay={60}>
            <div className="flex items-center gap-3">
              <span id="bill-m" className={cn("text-sm font-medium transition-colors", !yearly ? "text-ink" : "text-slate")}>
                Monthly
              </span>
              <button
                role="switch"
                aria-checked={yearly}
                aria-labelledby="bill-m bill-y"
                onClick={() => setYearly((y) => !y)}
                className={cn("relative h-6 w-11 shrink-0 rounded-full transition-colors duration-200", yearly ? "bg-cobalt" : "bg-line")}
              >
                <span className={cn("absolute left-0.5 top-0.5 h-5 w-5 rounded-full bg-white shadow-sm transition-transform duration-200", yearly && "translate-x-5")} />
              </button>
              <span id="bill-y" className={cn("text-sm font-medium transition-colors", yearly ? "text-ink" : "text-slate")}>
                Yearly
              </span>
              <span className="rounded-full bg-ok-soft px-2 py-0.5 text-xs font-medium text-ok">Save 20%</span>
            </div>
          </Reveal>
        </div>

        <div className="mt-12 grid gap-5 md:grid-cols-3">
          {plans.map((p, i) => {
            const price = yearly ? p.yearly : p.monthly;
            return (
              <Reveal key={p.name} delay={i * 70} className="h-full">
                <div
                  className={cn(
                    "flex h-full flex-col rounded-2xl border bg-white p-6 transition-shadow duration-200 hover:shadow-card sm:p-7",
                    p.featured ? "border-cobalt shadow-[0_0_0_1px_var(--color-cobalt)]" : "border-line"
                  )}
                >
                  <div className="flex h-6 items-center justify-between">
                    <h3 className="text-lg font-semibold tracking-tight">{p.name}</h3>
                    {p.featured && <span className="rounded-full bg-cobalt-soft px-2.5 py-0.5 text-xs font-medium text-cobalt">Recommended</span>}
                  </div>
                  <p className="mt-2 min-h-[50px] text-[15px] leading-relaxed text-slate">{p.blurb}</p>

                  <div className="mt-6 flex items-baseline gap-1.5">
                    <span key={price} className="landing-fade-in text-5xl font-bold tracking-[-0.03em] tabular-nums">
                      ${price}
                    </span>
                    <span className="text-sm text-slate">/ month</span>
                  </div>
                  <p className="mt-1 h-5 text-[13px] text-slate">
                    {p.monthly === 0 ? "Free forever" : yearly ? `Billed $${p.yearly * 12} yearly` : "Billed monthly"}
                  </p>

                  <Button
                    size="lg"
                    variant={p.featured ? "primary" : "secondary"}
                    className="mt-6 w-full"
                    onClick={() => openSignup(p.name)}
                  >
                    {p.cta}
                  </Button>

                  <ul className="mt-7 flex flex-1 flex-col gap-3 border-t border-line pt-6">
                    {p.features.map((f, j) => (
                      <li key={f} className="flex items-start gap-3 text-[15px]">
                        <Icon name="check" size={16} stroke={2.2} className={cn("mt-1 shrink-0", p.featured ? "text-cobalt" : "text-ok")} />
                        <span className={cn(p.name === "Studio" && j === 0 && "font-medium")}>{f}</span>
                      </li>
                    ))}
                  </ul>
                </div>
              </Reveal>
            );
          })}
        </div>
        <p className="mt-6 text-center text-[13px] text-slate">Draftly is a fictional product — pricing shown is sample content for this design.</p>
      </Container>
    </section>
  );
}
