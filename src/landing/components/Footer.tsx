import { useApp } from "./AppProvider";
import { Container, Logo } from "./ui";

type L = { label: string; href?: string };
const columns: { title: string; links: L[] }[] = [
  { title: "Product", links: [{ label: "Features", href: "#features" }, { label: "Pricing", href: "#pricing" }, { label: "Changelog" }] },
  { title: "Resources", links: [{ label: "Help Center" }, { label: "Documentation" }, { label: "Guides" }] },
  { title: "Company", links: [{ label: "About" }, { label: "Contact" }, { label: "Privacy" }] },
  { title: "Social", links: [{ label: "Instagram" }, { label: "LinkedIn" }, { label: "X" }] },
];

export function Footer() {
  const { notify } = useApp();
  return (
    <footer className="border-t border-line bg-paper">
      <Container className="py-14 sm:py-16">
        <div className="grid gap-12 lg:grid-cols-12">
          <div className="lg:col-span-4">
            <a href="#top" aria-label="Draftly home">
              <Logo />
            </a>
            <p className="mt-4 max-w-[260px] text-[15px] leading-relaxed text-slate">Thoughtful collaboration for people who create.</p>
          </div>
          <nav aria-label="Footer" className="grid grid-cols-2 gap-x-6 gap-y-10 sm:grid-cols-4 lg:col-span-8">
            {columns.map((c) => (
              <div key={c.title}>
                <h3 className="text-xs font-medium uppercase tracking-[0.14em] text-slate">{c.title}</h3>
                <ul className="mt-4 flex flex-col gap-3">
                  {c.links.map((l) => (
                    <li key={l.label}>
                      {l.href ? (
                        <a href={l.href} className="text-[15px] transition-colors hover:text-cobalt">
                          {l.label}
                        </a>
                      ) : (
                        <button onClick={() => notify(`${l.label} isn't part of this demo site.`)} className="text-[15px] transition-colors hover:text-cobalt">
                          {l.label}
                        </button>
                      )}
                    </li>
                  ))}
                </ul>
              </div>
            ))}
          </nav>
        </div>
        <div className="mt-14 flex flex-col gap-2 border-t border-line pt-6 text-[13px] text-slate sm:flex-row sm:items-center sm:justify-between">
          <p>© {new Date().getFullYear()} Draftly. All rights reserved.</p>
          <p>Draftly is a fictional product created for design demonstration.</p>
        </div>
      </Container>
    </footer>
  );
}
