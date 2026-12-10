import { ShowcaseDashboard } from "./mock/ShowcaseDashboard";
import { Container, Reveal, SectionHeader } from "./ui";

const notes = [
  { k: "Moving", t: "What's moving", d: "Progress, stages and revision rounds update as work and feedback come in." },
  { k: "Waiting", t: "What's waiting", d: "See exactly which approvals are with the client, and for how long." },
  { k: "Attention", t: "What needs you", d: "New comments and change requests rise to the top so nothing slips." },
];

export function Showcase() {
  return (
    <section id="product" className="border-t border-line bg-mist py-20 sm:py-28">
      <Container>
        <Reveal>
          <SectionHeader
            eyebrow="The platform"
            title="Your entire project, in one view."
            text="See what's moving, what's waiting and what needs your attention."
          />
        </Reveal>

        <Reveal delay={80} className="mt-12 sm:mt-16">
          <div className="rounded-2xl border border-line bg-paper/60 p-2 sm:p-4">
            <ShowcaseDashboard />
          </div>
        </Reveal>

        <div className="mt-10 grid gap-8 sm:grid-cols-3 sm:gap-6">
          {notes.map((n, i) => (
            <Reveal key={n.k} delay={i * 80}>
              <div className="border-t border-ink pt-4">
                <p className="text-sm font-semibold">{n.t}</p>
                <p className="mt-1.5 text-[15px] leading-relaxed text-slate">{n.d}</p>
              </div>
            </Reveal>
          ))}
        </div>
      </Container>
    </section>
  );
}
