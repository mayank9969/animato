import { Icon } from "./Icon";
import { Avatar, MockLabel, Progress, StatusPill } from "./mock/primitives";
import { Button, Container, Eyebrow, Reveal } from "./ui";

const problems = [
  { t: "Feedback buried in email threads", d: "Comments hide inside “Re: Re: Final v3” and surface two weeks too late." },
  { t: "Revision requests scattered everywhere", d: "One change by email, another by text, a third in a call you didn't record." },
  { t: "Unclear approval status", d: "Is that a yes? A maybe? Nobody can say what was actually signed off." },
  { t: "Constantly chasing clients", d: "Every polite nudge costs you time you could have spent on the work." },
];

export function Problem() {
  return (
    <section id="why" className="border-t border-line py-20 sm:py-28">
      <Container>
        <div className="grid gap-12 lg:grid-cols-12 lg:gap-16">
          <div className="lg:col-span-5">
            <Reveal>
              <Eyebrow className="mb-5">The problem</Eyebrow>
              <h2 className="text-[32px] font-semibold leading-[1.1] tracking-[-0.025em] sm:text-[44px]">
                Your work deserves better than scattered messages.
              </h2>
              <p className="mt-5 text-base leading-relaxed text-slate sm:text-lg">
                Most client projects don&apos;t stall on the work. They stall on the conversation around it.
              </p>
            </Reveal>
            <Reveal delay={80}>
              <ul className="mt-10 border-t border-line">
                {problems.map((p, i) => (
                  <li key={p.t} className="grid grid-cols-[32px_1fr] gap-3 border-b border-line py-5">
                    <span className="pt-0.5 text-sm font-medium tabular-nums text-slate">0{i + 1}</span>
                    <div>
                      <h3 className="text-base font-semibold tracking-tight">{p.t}</h3>
                      <p className="mt-1 text-[15px] leading-relaxed text-slate">{p.d}</p>
                    </div>
                  </li>
                ))}
              </ul>
            </Reveal>
          </div>

          <div className="lg:col-span-7">
            <Reveal delay={100}>
              <div className="grid gap-4 sm:grid-cols-2">
                <Scattered />
                <Structured />
              </div>
              <div className="mt-4 rounded-xl border border-line bg-mist p-6 sm:p-8">
                <p className="text-xl font-semibold leading-snug tracking-tight sm:text-2xl">
                  Draftly is the one workspace where feedback, files and approvals live together.
                </p>
                <p className="mt-3 max-w-[480px] text-[15px] leading-relaxed text-slate">
                  Every comment is pinned to the work it&apos;s about, every revision has an owner, and every approval is on the record.
                </p>
                <Button variant="secondary" href="#features" arrow className="mt-6">
                  Explore the platform
                </Button>
              </div>
            </Reveal>
          </div>
        </div>
      </Container>
    </section>
  );
}

function Scattered() {
  const items = [
    { src: "Email", text: "Re: Re: Re: Homepage v3 — a few thoughts…", meta: "Mon 9:12", rot: "-rotate-[0.6deg]" },
    { src: "Messages", text: "can we make the logo bigger? also the blue", meta: "Tue 22:40", rot: "rotate-[0.5deg]" },
    { src: "Voicemail", text: "Missed call · 0:48", meta: "Wed 08:05", rot: "-rotate-[0.3deg]" },
    { src: "Email", text: "Sorry — one more tiny thing before we sign off", meta: "Thu 17:31", rot: "rotate-[0.7deg]" },
    { src: "Messages", text: "is this the final one??", meta: "Fri 11:20", rot: "-rotate-[0.5deg]" },
  ];
  return (
    <div className="rounded-xl border border-dashed border-line bg-paper p-4 sm:p-5">
      <div className="flex items-center justify-between">
        <MockLabel>Before</MockLabel>
        <span className="text-xs text-slate">5 places</span>
      </div>
      <ul className="mt-4 flex flex-col gap-2.5">
        {items.map((m) => (
          <li key={m.text} className={`rounded-lg border border-line bg-white px-3 py-2.5 opacity-90 transition-transform duration-300 hover:rotate-0 ${m.rot}`}>
            <div className="flex items-center justify-between text-[11px] text-slate">
              <span className="font-medium">{m.src}</span>
              <span>{m.meta}</span>
            </div>
            <p className="mt-1 text-[13px] leading-snug text-slate">{m.text}</p>
          </li>
        ))}
      </ul>
      <p className="mt-4 text-[13px] text-slate">Which version? Which comment? Who said yes?</p>
    </div>
  );
}

function Structured() {
  return (
    <div className="flex flex-col rounded-xl border border-line bg-white p-4 shadow-card sm:p-5">
      <div className="flex items-center justify-between">
        <MockLabel className="text-cobalt">With Draftly</MockLabel>
        <span className="text-xs text-slate">1 workspace</span>
      </div>
      <div className="mt-4 rounded-lg border border-line p-3">
        <div className="flex items-start justify-between gap-2">
          <div>
            <p className="text-[13px] font-semibold">Aurora Studio Website</p>
            <p className="text-xs text-slate">Olivia Bennett</p>
          </div>
          <StatusPill status="review" />
        </div>
        <div className="mt-3 flex items-center gap-2.5">
          <Progress value={78} />
          <span className="text-xs font-medium tabular-nums">78%</span>
        </div>
      </div>

      <MockLabel className="mt-4">Open · 2</MockLabel>
      <ul className="mt-2 flex flex-col gap-2">
        {[
          ["Larger hero headline on mobile", "Olivia"],
          ["Try CTA in darker blue", "Olivia"],
        ].map(([t, w]) => (
          <li key={t} className="flex items-start gap-2 rounded-lg bg-paper px-2.5 py-2">
            <Avatar name={w + " B"} size={20} tone={0} className="mt-px" />
            <span className="text-[13px] leading-snug">{t}</span>
          </li>
        ))}
      </ul>
      <MockLabel className="mt-4">Resolved · 6</MockLabel>
      <ul className="mt-2 flex flex-col gap-1.5">
        {["Update footer links", "Swap team photo"].map((t) => (
          <li key={t} className="flex items-center gap-2 px-1 text-[13px] text-slate">
            <span className="grid h-4 w-4 place-items-center rounded-full bg-ok-soft text-ok">
              <Icon name="check" size={10} stroke={3} />
            </span>
            <span className="line-through decoration-slate/40">{t}</span>
          </li>
        ))}
      </ul>
      <div className="mt-auto flex items-center justify-between border-t border-line pt-3">
        <span className="text-xs text-slate">Approval</span>
        <StatusPill status="pending" label="Awaiting Olivia" />
      </div>
    </div>
  );
}
