import { Avatar } from "./mock/primitives";
import { Container, Reveal, SectionHeader } from "./ui";

const items = [
  {
    quote: "I used to dig through three inboxes to find one note about a button. Now every comment sits right on the page it's about.",
    name: "Daniel Okafor",
    role: "Independent web developer",
    tone: 0,
  },
  {
    quote: "My clients finally know what they're approving. The yes-or-changes step means I stop second-guessing whether a project is really done.",
    name: "Priya Raman",
    role: "Freelance brand designer",
    tone: 1,
  },
  {
    quote: "We onboard every new client into a Draftly project on day one. It's the first thing they see, and it sets a calm, organised tone.",
    name: "Marta Lindqvist",
    role: "Owner, Fieldhouse Studio",
    tone: 2,
  },
];

export function Testimonials() {
  return (
    <section className="border-t border-line bg-white py-20 sm:py-28">
      <Container>
        <Reveal>
          <SectionHeader eyebrow="Testimonials" title="Made for people who make things." />
        </Reveal>
        <div className="mt-12 grid gap-5 md:grid-cols-3">
          {items.map((t, i) => (
            <Reveal key={t.name} delay={i * 70} className="h-full">
              <figure className="flex h-full flex-col rounded-2xl border border-line bg-paper p-6 transition-colors duration-200 hover:border-ink/20 sm:p-7">
                <blockquote className="flex-1 text-[17px] leading-relaxed tracking-[-0.005em]">{t.quote}</blockquote>
                <figcaption className="mt-8 flex items-center gap-3 border-t border-line pt-5">
                  <Avatar name={t.name} size={36} tone={t.tone} />
                  <div>
                    <p className="text-sm font-semibold leading-tight">{t.name}</p>
                    <p className="mt-0.5 text-[13px] leading-tight text-slate">{t.role}</p>
                  </div>
                </figcaption>
              </figure>
            </Reveal>
          ))}
        </div>
        <p className="mt-6 text-[13px] text-slate">Sample testimonials written for this fictional product — not real customer reviews.</p>
      </Container>
    </section>
  );
}
