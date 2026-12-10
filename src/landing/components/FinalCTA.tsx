import { useApp } from "./AppProvider";
import { Icon } from "./Icon";
import { Avatar } from "./mock/primitives";
import { Button, Container, Reveal } from "./ui";

export function FinalCTA() {
  const { openSignup } = useApp();
  return (
    <section className="px-0 pb-16 sm:pb-24">
      <Container>
        <Reveal>
          <div className="relative overflow-hidden rounded-3xl bg-ink px-6 py-16 text-white sm:px-14 sm:py-24">
            <div
              aria-hidden="true"
              className="pointer-events-none absolute inset-0 [background-image:linear-gradient(to_right,rgba(255,255,255,0.06)_1px,transparent_1px)] [background-size:calc(100%/6)_100%] [mask-image:linear-gradient(to_bottom,black,transparent)] md:[background-size:calc(100%/12)_100%]"
            />
            <div className="relative grid items-center gap-12 lg:grid-cols-12">
              <div className="lg:col-span-7">
                <h2 className="text-[36px] font-bold leading-[1.04] tracking-[-0.03em] sm:text-[56px]">
                  Spend less time chasing. More time creating.
                </h2>
                <p className="mt-5 max-w-[460px] text-base leading-relaxed text-white/65 sm:text-lg">
                  Bring your projects, clients and feedback together with Draftly.
                </p>
                <div className="mt-8 flex flex-col gap-3 sm:flex-row sm:items-center">
                  <Button size="lg" arrow onClick={() => openSignup()} className="max-sm:w-full">
                    Start for free
                  </Button>
                  <span className="text-sm text-white/55">Free plan · No card required</span>
                </div>
              </div>

              <div className="hidden lg:col-span-5 lg:block" aria-hidden="true">
                <div className="relative ml-auto h-[250px] max-w-[360px]">
                  <div className="absolute left-0 top-0 w-[280px] rounded-xl border border-white/10 bg-white/[0.04] p-4">
                    <div className="flex items-center gap-2.5">
                      <Avatar name="Olivia Bennett" size={28} tone={0} />
                      <div>
                        <p className="text-[13px] font-medium">Olivia Bennett</p>
                        <p className="text-xs text-white/50">Aurora Studio Website</p>
                      </div>
                    </div>
                    <p className="mt-3 text-[13px] leading-snug text-white/80">“Looks perfect. Approving the final design now.”</p>
                  </div>
                  <div className="absolute bottom-0 right-0 flex w-[280px] items-center gap-3 rounded-xl bg-white p-4 text-ink shadow-frame">
                    <span className="grid h-9 w-9 place-items-center rounded-full bg-ok-soft text-ok">
                      <Icon name="check" size={18} stroke={2.4} />
                    </span>
                    <div>
                      <p className="text-sm font-semibold">Approved</p>
                      <p className="text-xs text-slate">Final design · just now</p>
                    </div>
                  </div>
                </div>
              </div>
            </div>
          </div>
        </Reveal>
      </Container>
    </section>
  );
}
