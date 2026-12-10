import { Icon } from "./Icon";
import { Avatar, StatusPill } from "./mock/primitives";
import { Container, Reveal, SectionHeader } from "./ui";

const steps = [
  {
    n: "01",
    label: "Create a project",
    text: "Set up a project and invite your client.",
    chip: (
      <div className="flex items-center gap-2.5">
        <Avatar name="Olivia Bennett" size={28} tone={0} />
        <div className="min-w-0 flex-1">
          <p className="truncate text-[13px] font-semibold">Aurora Studio Website</p>
          <p className="truncate text-xs text-slate">Invite sent to olivia@bennett.co</p>
        </div>
        <Icon name="mail" size={16} className="text-slate" />
      </div>
    ),
  },
  {
    n: "02",
    label: "Collect feedback",
    text: "Share your work and receive organised comments and revision requests.",
    chip: (
      <div className="flex items-center gap-2.5">
        <span className="grid h-6 w-6 shrink-0 place-items-center rounded-full rounded-bl-none bg-cobalt text-[11px] font-semibold text-white">2</span>
        <div className="min-w-0 flex-1">
          <p className="truncate text-[13px] font-semibold">4 new comments</p>
          <p className="truncate text-xs text-slate">1 revision request</p>
        </div>
        <StatusPill status="review" />
      </div>
    ),
  },
  {
    n: "03",
    label: "Get approved",
    text: "Resolve feedback, finalise deliverables and receive client approval.",
    chip: (
      <div className="flex items-center gap-2.5">
        <span className="grid h-7 w-7 shrink-0 place-items-center rounded-full bg-ok-soft text-ok">
          <Icon name="check" size={14} stroke={2.4} />
        </span>
        <div className="min-w-0 flex-1">
          <p className="truncate text-[13px] font-semibold">Final design approved</p>
          <p className="truncate text-xs text-slate">Signed off by Olivia</p>
        </div>
        <StatusPill status="approved" />
      </div>
    ),
  },
];

export function HowItWorks() {
  return (
    <section id="how-it-works" className="border-t border-line py-20 sm:py-28">
      <Container>
        <Reveal>
          <SectionHeader eyebrow="How it works" title="From first draft to final approval." />
        </Reveal>

        <ol className="relative mt-14 grid gap-0 sm:mt-20 md:grid-cols-3 md:gap-8">
          {/* connecting line */}
          <span aria-hidden="true" className="absolute left-[15px] top-2 bottom-2 w-px bg-line md:inset-x-0 md:left-0 md:top-[15px] md:bottom-auto md:h-px md:w-full" />
          {steps.map((s, i) => (
            <li key={s.n} className="relative pb-12 pl-12 last:pb-0 md:pb-0 md:pl-0 md:pt-14">
              <span className="absolute left-0 top-0 grid h-[31px] w-[31px] place-items-center rounded-full border border-line bg-paper text-xs font-semibold tabular-nums text-cobalt">
                {i + 1}
              </span>
              <Reveal delay={i * 90}>
                <p className="text-sm font-medium tabular-nums text-slate">{s.n}</p>
                <h3 className="mt-2 text-xs font-semibold uppercase tracking-[0.14em] text-ink">{s.label}</h3>
                <p className="mt-3 max-w-[320px] md:min-h-[84px] text-xl font-semibold leading-snug tracking-tight">{s.text}</p>
                <div className="mt-6 max-w-[360px] rounded-xl border border-line bg-white p-3.5 shadow-card transition-transform duration-300 hover:-translate-y-0.5">{s.chip}</div>
              </Reveal>
            </li>
          ))}
        </ol>
      </Container>
    </section>
  );
}
