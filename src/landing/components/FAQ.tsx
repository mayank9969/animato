import { useState } from "react";
import { cn } from "../utils/cn";
import { Icon } from "./Icon";
import { Container, Reveal, SectionHeader } from "./ui";

const faqs = [
  { q: "What is Draftly?", a: "Draftly is a client collaboration platform. It brings project feedback, revisions, files and approvals into one organised workspace, so you're not piecing them together from email and chat." },
  { q: "Who is Draftly designed for?", a: "Freelance web developers, UI/UX and graphic designers, branding agencies and small creative studios. Anyone who sends work to clients and needs clear feedback and sign-off." },
  { q: "How do I invite clients?", a: "Create a project, add your client's email address and send the invite. They get a secure link to the project and can comment and approve without needing to build an account first." },
  { q: "Can clients leave feedback directly on designs?", a: "Yes. Clients can pin comments to exact spots on website previews and design files, reply in threads and see which items have been resolved." },
  { q: "Can I manage multiple projects?", a: "Absolutely. The Free plan includes up to 2 active projects, and Pro and Studio give you unlimited projects with status, progress and revision tracking for each." },
  { q: "Can clients approve completed work?", a: "Yes. When a deliverable is ready, clients can approve it or request revisions in one click. Every decision is recorded on the project so there's never any doubt about what was signed off." },
  { q: "Is there a free plan?", a: "Yes. The Free plan includes 2 active projects, basic feedback collection, limited file sharing, client invitations and a basic dashboard. Upgrade whenever you need more." },
];

export function FAQ() {
  const [open, setOpen] = useState<number | null>(0);
  return (
    <section id="faq" className="border-t border-line py-20 sm:py-28">
      <Container>
        <div className="grid gap-12 lg:grid-cols-12 lg:gap-16">
          <Reveal className="lg:col-span-4">
            <SectionHeader eyebrow="FAQ" title="Questions, answered." text="Everything you need to know before getting started." />
          </Reveal>
          <Reveal delay={80} className="lg:col-span-8">
            <ul className="border-t border-line">
              {faqs.map((f, i) => {
                const isOpen = open === i;
                return (
                  <li key={f.q} className="border-b border-line">
                    <h3>
                      <button
                        id={`faq-btn-${i}`}
                        aria-expanded={isOpen}
                        aria-controls={`faq-panel-${i}`}
                        onClick={() => setOpen(isOpen ? null : i)}
                        className="group flex w-full items-center justify-between gap-6 py-5 text-left"
                      >
                        <span className={cn("text-lg font-medium tracking-tight transition-colors group-hover:text-cobalt", isOpen && "text-cobalt")}>{f.q}</span>
                        <span
                          className={cn(
                            "grid h-8 w-8 shrink-0 place-items-center rounded-full border border-line bg-white text-ink transition-all duration-300",
                            isOpen && "rotate-45 border-cobalt bg-cobalt text-white"
                          )}
                        >
                          <Icon name="plus" size={16} />
                        </span>
                      </button>
                    </h3>
                    <div id={`faq-panel-${i}`} role="region" aria-labelledby={`faq-btn-${i}`} className="acc-panel" data-open={isOpen}>
                      <div className="overflow-hidden">
                        <p className={cn("max-w-[620px] pb-6 text-base leading-relaxed text-slate transition-opacity duration-300", isOpen ? "opacity-100" : "opacity-0")}>{f.a}</p>
                      </div>
                    </div>
                  </li>
                );
              })}
            </ul>
          </Reveal>
        </div>
      </Container>
    </section>
  );
}
