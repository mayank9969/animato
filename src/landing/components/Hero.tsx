import { useApp } from "./AppProvider";
import { HeroDashboard } from "./mock/HeroDashboard";
import { Button, Container, Eyebrow, Reveal } from "./ui";

export function Hero() {
  const { openSignup } = useApp();
  return (
    <section id="top" className="relative overflow-hidden pt-28 sm:pt-36">
      {/* Swiss grid backdrop */}
      <div
        aria-hidden="true"
        className="pointer-events-none absolute inset-0 [background-image:linear-gradient(to_right,rgba(23,25,29,0.045)_1px,transparent_1px)] [background-size:calc(100%/6)_100%] [mask-image:linear-gradient(to_bottom,black,transparent_85%)] md:[background-size:calc(100%/12)_100%]"
      />
      <Container className="relative">
        <div className="grid gap-8 lg:grid-cols-12 lg:items-end lg:gap-10">
          <div className="lg:col-span-8">
            <Reveal>
              <Eyebrow>The client collaboration workspace</Eyebrow>
            </Reveal>
            <Reveal delay={60}>
              <h1 className="mt-6 text-[44px] font-bold leading-[1.02] tracking-[-0.035em] sm:text-[68px] lg:text-[80px]">
                Client feedback, <span className="text-cobalt">finally</span> under control.
              </h1>
            </Reveal>
          </div>
          <div className="lg:col-span-4 lg:pb-3">
            <Reveal delay={140}>
              <p className="text-base leading-relaxed text-slate sm:text-lg">
                One place for every comment, revision and approval. Draftly keeps your projects organised so you can focus on creating great work.
              </p>
              <div className="mt-7 flex flex-col gap-3 sm:flex-row">
                <Button size="lg" arrow onClick={() => openSignup()} className="max-sm:w-full">
                  Start for free
                </Button>
                <Button size="lg" variant="secondary" href="#how-it-works" className="max-sm:w-full">
                  See how it works
                </Button>
              </div>
              <p className="mt-5 text-sm text-slate">Built for independent creators and ambitious creative teams.</p>
            </Reveal>
          </div>
        </div>

        <Reveal delay={220} className="relative mt-14 sm:mt-20">
          <div className="transition-transform duration-500 will-change-transform hover:-translate-y-1">
            <HeroDashboard />
          </div>
        </Reveal>
      </Container>
      {/* Soft fade into next section */}
      <div className="h-16 sm:h-24" />
    </section>
  );
}
