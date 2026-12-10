import type { ReactNode } from "react";
import { cn } from "../utils/cn";
import { Icon } from "./Icon";
import { ApprovalMock, FeedbackMock, FilesMock, TrackingMock } from "./mock/FeatureMocks";
import { Container, Reveal, SectionHeader } from "./ui";

const features: {
  n: string;
  title: string;
  text: string;
  points: string[];
  visual: ReactNode;
}[] = [
  {
    n: "01",
    title: "Visual feedback",
    text: "Clients leave comments directly on website previews and design files. No screenshots, no guessing which button they meant.",
    points: ["Pin comments to any element", "Threaded replies and resolve states", "Works on live previews and static files"],
    visual: <FeedbackMock />,
  },
  {
    n: "02",
    title: "Project tracking",
    text: "Keep every project organised with clear progress indicators, status labels and revision tracking.",
    points: ["Status and progress at a glance", "Revision rounds that stay in scope", "Filter by what needs your attention"],
    visual: <TrackingMock />,
  },
  {
    n: "03",
    title: "File sharing",
    text: "Share documents, design files, assets and project resources in one organised workspace.",
    points: ["Versioned files, newest first", "Organised by project and category", "One link for the whole client"],
    visual: <FilesMock />,
  },
  {
    n: "04",
    title: "Client approvals",
    text: "Allow clients to review completed work, approve deliverables or request revisions, all on the record.",
    points: ["One-click approve or request changes", "Clear pending, approved and revision states", "A permanent trail of every decision"],
    visual: <ApprovalMock />,
  },
];

export function Features() {
  return (
    <section id="features" className="border-t border-line bg-white py-20 sm:py-28">
      <Container>
        <Reveal>
          <SectionHeader eyebrow="Features" title="Everything your projects need. Nothing they don't." />
        </Reveal>

        <div className="mt-16 flex flex-col gap-20 sm:mt-20 sm:gap-28">
          {features.map((f, i) => (
            <article key={f.n} className="grid items-center gap-8 lg:grid-cols-12 lg:gap-14">
              <Reveal className={cn("lg:col-span-5", i % 2 === 1 && "lg:order-2")}>
                <p className="flex items-center gap-3 text-sm font-medium tabular-nums text-cobalt">
                  {f.n}
                  <span className="h-px w-8 bg-cobalt/40" />
                </p>
                <h3 className="mt-4 text-[28px] font-semibold leading-[1.1] tracking-[-0.02em] sm:text-[36px]">{f.title}</h3>
                <p className="mt-4 text-base leading-relaxed text-slate sm:text-[17px]">{f.text}</p>
                <ul className="mt-6 flex flex-col gap-3">
                  {f.points.map((p) => (
                    <li key={p} className="flex items-start gap-3 text-[15px]">
                      <span className="mt-0.5 grid h-5 w-5 shrink-0 place-items-center rounded-full bg-cobalt-soft text-cobalt">
                        <Icon name="check" size={12} stroke={2.6} />
                      </span>
                      {p}
                    </li>
                  ))}
                </ul>
              </Reveal>
              <Reveal delay={80} className={cn("min-w-0 lg:col-span-7", i % 2 === 1 && "lg:order-1")}>
                <div className="rounded-2xl border border-line bg-mist p-3 sm:p-8">
                  <div className="transition-transform duration-300 hover:-translate-y-0.5">{f.visual}</div>
                </div>
              </Reveal>
            </article>
          ))}
        </div>
      </Container>
    </section>
  );
}
