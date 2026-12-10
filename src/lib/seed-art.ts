// Demo artwork. Seeded files are rendered on demand from their "seed:*" storage key,
// so the demo workspace needs no binary assets on disk. Uploaded files are stored normally.

const esc = (s: string) => s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
const F = `font-family="DM Sans, Helvetica, Arial, sans-serif"`;

function wrap(w: number, h: number, body: string) {
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${w} ${h}" width="${w}" height="${h}" ${F}>${body}</svg>`;
}

function bars(x: number, y: number, widths: number[], color: string, gap = 18, h = 9) {
  return widths.map((w, i) => `<rect x="${x}" y="${y + i * gap}" width="${w}" height="${h}" rx="4.5" fill="${color}"/>`).join("");
}

function website(o: {
  brand: string; nav: string[]; bg: string; heroBg: string; ink: string; accent: string;
  h1: [string, string]; sub: string; gap: number; h1Size: number; cards: [string, string][]; cta: string; phone: boolean;
}) {
  let b = "";
  b += `<text x="60" y="64" font-size="26" font-weight="700" fill="${o.ink}">${esc(o.brand)}</text>`;
  o.nav.forEach((n, i) => (b += `<text x="${540 + i * 105}" y="62" font-size="16" fill="${o.ink}" opacity=".65">${esc(n)}</text>`));
  b += `<rect x="1000" y="36" width="140" height="44" rx="22" fill="${o.accent}"/><text x="1070" y="64" font-size="15" font-weight="600" fill="#fff" text-anchor="middle">${esc(o.cta)}</text>`;
  const hy = 110;
  b += `<rect x="40" y="${hy}" width="1120" height="520" rx="28" fill="${o.heroBg}"/>`;
  b += `<text x="90" y="${hy + 200}" font-size="${o.h1Size}" font-weight="700" fill="${o.ink}">${esc(o.h1[0])}</text>`;
  b += `<text x="90" y="${hy + 200 + o.h1Size * 1.15}" font-size="${o.h1Size}" font-weight="700" fill="${o.accent}">${esc(o.h1[1])}</text>`;
  b += `<text x="90" y="${hy + 200 + o.h1Size * 1.15 + 56}" font-size="19" fill="${o.ink}" opacity=".65">${esc(o.sub)}</text>`;
  b += `<rect x="90" y="${hy + 400}" width="180" height="54" rx="27" fill="${o.accent}"/><text x="180" y="${hy + 433}" font-size="17" font-weight="600" fill="#fff" text-anchor="middle">Start a project</text>`;
  b += `<rect x="290" y="${hy + 400}" width="160" height="54" rx="27" fill="none" stroke="${o.ink}" stroke-opacity=".25" stroke-width="2"/><text x="370" y="${hy + 433}" font-size="17" font-weight="600" fill="${o.ink}" text-anchor="middle">View work</text>`;
  b += `<rect x="790" y="${hy + 50}" width="320" height="420" rx="22" fill="${o.accent}" opacity=".16"/><circle cx="950" cy="${hy + 200}" r="90" fill="${o.accent}" opacity=".7"/><rect x="830" y="${hy + 330}" width="240" height="22" rx="11" fill="${o.ink}" opacity=".18"/><rect x="830" y="${hy + 370}" width="170" height="22" rx="11" fill="${o.ink}" opacity=".12"/>`;
  let y = hy + 520 + o.gap;
  b += `<text x="60" y="${y + 30}" font-size="30" font-weight="700" fill="${o.ink}">What we do</text>`;
  y += 70;
  o.cards.forEach((c, i) => {
    const x = 60 + i * 370;
    b += `<rect x="${x}" y="${y}" width="340" height="250" rx="20" fill="#fff" stroke="${o.ink}" stroke-opacity=".08"/><circle cx="${x + 50}" cy="${y + 56}" r="26" fill="${o.accent}" opacity="${0.25 + i * 0.2}"/>`;
    b += `<text x="${x + 30}" y="${y + 130}" font-size="22" font-weight="700" fill="${o.ink}">${esc(c[0])}</text><text x="${x + 30}" y="${y + 160}" font-size="15" fill="${o.ink}" opacity=".6">${esc(c[1])}</text>`;
    b += bars(x + 30, y + 190, [260, 200], o.ink + "20");
  });
  y += 250 + o.gap;
  b += `<rect x="40" y="${y}" width="1120" height="300" rx="28" fill="${o.ink}"/>`;
  b += `<text x="90" y="${y + 100}" font-size="34" font-weight="700" fill="#fff">“They made the whole process effortless.”</text>`;
  b += `<text x="90" y="${y + 150}" font-size="17" fill="#fff" opacity=".6">Client testimonial · 5 projects delivered</text>`;
  [["120+", "Projects"], ["98%", "On time"], ["4.9", "Rating"]].forEach((s, i) => {
    b += `<text x="${90 + i * 200}" y="${y + 240}" font-size="40" font-weight="700" fill="#fff">${s[0]}</text><text x="${90 + i * 200}" y="${y + 268}" font-size="14" fill="#fff" opacity=".6">${s[1]}</text>`;
  });
  if (o.phone) {
    b += `<rect x="900" y="${y + 40}" width="150" height="250" rx="22" fill="#fff"/><rect x="915" y="${y + 60}" width="120" height="14" rx="7" fill="${o.accent}"/><rect x="1000" y="${y + 90}" width="22" height="3" fill="${o.ink}"/><rect x="1000" y="${y + 98}" width="22" height="3" fill="${o.ink}"/><rect x="1000" y="${y + 106}" width="22" height="3" fill="${o.ink}"/>${bars(915, y + 140, [100, 80, 110, 60], o.ink + "30", 22)}`;
  }
  y += 300 + o.gap;
  b += `<rect x="40" y="${y}" width="1120" height="150" rx="28" fill="${o.accent}"/><text x="600" y="${y + 70}" font-size="32" font-weight="700" fill="#fff" text-anchor="middle">Ready to build something remarkable?</text><text x="600" y="${y + 110}" font-size="17" fill="#fff" opacity=".8" text-anchor="middle">hello@${esc(o.brand.toLowerCase().replace(/\s/g, ""))}.studio</text>`;
  y += 150 + 50;
  b += `<text x="60" y="${y + 20}" font-size="14" fill="${o.ink}" opacity=".5">© 2026 ${esc(o.brand)} · Privacy · Terms</text>`;
  y += 60;
  return wrap(1200, y, `<rect width="1200" height="${y}" fill="${o.bg}"/>` + b);
}

function brand(o: { name: string; colors: string[]; v2: boolean }) {
  let b = `<rect width="1200" height="900" fill="#FAFAF8"/>`;
  b += `<rect x="40" y="40" width="540" height="420" rx="24" fill="${o.colors[0]}"/>`;
  b += `<circle cx="250" cy="250" r="78" fill="${o.colors[1]}"/><path d="M250 172 L328 250 L250 328 L172 250 Z" fill="#fff" opacity=".9"/>`;
  b += `<text x="360" y="268" font-size="${o.v2 ? 52 : 44}" font-weight="700" fill="#fff">${esc(o.name)}</text>`;
  b += `<text x="360" y="300" font-size="15" fill="#fff" opacity=".7">${o.v2 ? "Final lockup" : "Concept lockup"}</text>`;
  o.colors.forEach((c, i) => {
    b += `<rect x="${620 + i * 105}" y="40" width="95" height="200" rx="16" fill="${c}"/><text x="${628 + i * 105}" y="222" font-size="13" font-weight="600" fill="#fff">${c}</text>`;
  });
  b += `<rect x="620" y="260" width="520" height="200" rx="24" fill="#fff" stroke="#E5E7EB"/><text x="660" y="380" font-size="110" font-weight="700" fill="${o.colors[0]}">Aa</text>`;
  b += bars(860, 320, [240, 200, 220, 150], "#17191D30", 26, 12);
  b += `<rect x="40" y="500" width="360" height="340" rx="24" fill="#fff" stroke="#E5E7EB"/><rect x="70" y="530" width="300" height="180" rx="14" fill="${o.colors[2]}"/><text x="100" y="600" font-size="26" font-weight="700" fill="#fff">${esc(o.name)}</text>` + bars(100, 740, [180, 140, 160], "#17191D25", 24, 10);
  b += `<rect x="430" y="500" width="360" height="340" rx="24" fill="${o.colors[1]}"/><circle cx="610" cy="670" r="90" fill="#fff" opacity=".9"/><path d="M610 600 L680 670 L610 740 L540 670 Z" fill="${o.colors[0]}"/>`;
  b += `<rect x="820" y="500" width="340" height="340" rx="24" fill="#17191D"/><text x="850" y="580" font-size="22" font-weight="700" fill="#fff">Brand voice</text>` + bars(850, 620, [260, 230, 250, 190, 220], "#ffffff40", 30, 11);
  return wrap(1200, 900, b);
}

function shop(o: { v2: boolean }) {
  const accent = "#1F3A5F";
  let b = `<rect width="1200" height="1500" fill="#FAFAF8"/>`;
  b += `<text x="60" y="64" font-size="26" font-weight="700" fill="#17191D">Northstar</text>`;
  ["Shop", "Collections", "Journal", "About"].forEach((n, i) => (b += `<text x="${460 + i * 110}" y="62" font-size="16" fill="#17191D" opacity=".65">${n}</text>`));
  b += `<rect x="1040" y="38" width="100" height="40" rx="20" fill="${accent}"/><text x="1090" y="64" font-size="15" font-weight="600" fill="#fff" text-anchor="middle">Cart (2)</text>`;
  b += `<rect x="40" y="110" width="1120" height="${o.v2 ? 420 : 340}" rx="24" fill="#E8EDF3"/><text x="90" y="230" font-size="${o.v2 ? 62 : 48}" font-weight="700" fill="#17191D">Gear for the long way home.</text><text x="90" y="285" font-size="19" fill="#17191D" opacity=".65">Spring collection — free shipping over £60.</text><rect x="90" y="320" width="170" height="54" rx="27" fill="${accent}"/><text x="175" y="353" font-size="17" font-weight="600" fill="#fff" text-anchor="middle">Shop now</text>`;
  const top = o.v2 ? 590 : 510;
  ["All", "Packs", "Jackets", "Footwear", "Accessories"].forEach((c, i) => {
    b += `<rect x="${60 + i * 130}" y="${top}" width="116" height="38" rx="19" fill="${i === 0 ? accent : "#fff"}" stroke="#17191D" stroke-opacity=".12"/><text x="${118 + i * 130}" y="${top + 25}" font-size="14" font-weight="600" fill="${i === 0 ? "#fff" : "#17191D"}" text-anchor="middle">${c}</text>`;
  });
  const cols = ["#C9D6E8", "#E8D9C9", "#D2E3D6", "#E3D2D2", "#D9D2E8", "#E8E4C9"];
  const names = ["Trail Pack 30L", "Ridge Shell", "Summit Boot", "Merino Beanie", "Field Tote", "Camp Mug"];
  names.forEach((n, i) => {
    const x = 60 + (i % 3) * 370;
    const y = top + 70 + Math.floor(i / 3) * 400;
    b += `<rect x="${x}" y="${y}" width="340" height="300" rx="18" fill="${cols[i]}"/><circle cx="${x + 170}" cy="${y + 150}" r="60" fill="#fff" opacity=".6"/>`;
    b += `<text x="${x}" y="${y + 335}" font-size="18" font-weight="700" fill="#17191D">${n}</text><text x="${x}" y="${y + 362}" font-size="16" fill="#17191D" opacity=".6">£${59 + i * 18}.00</text>`;
    b += `<rect x="${x + 240}" y="${y + 320}" width="100" height="38" rx="19" fill="${accent}"/><text x="${x + 290}" y="${y + 345}" font-size="13" font-weight="600" fill="#fff" text-anchor="middle">Add</text>`;
  });
  return wrap(1200, 1500, b);
}

function portfolio() {
  let b = `<rect width="1200" height="1300" fill="#FAFAF8"/>`;
  b += `<text x="60" y="64" font-size="22" font-weight="700" fill="#17191D">Daniel Brooks</text>`;
  ["Work", "About", "Contact"].forEach((n, i) => (b += `<text x="${860 + i * 100}" y="62" font-size="16" fill="#17191D" opacity=".65">${n}</text>`));
  b += `<text x="60" y="230" font-size="76" font-weight="700" fill="#17191D">Photographer &amp;</text><text x="60" y="320" font-size="76" font-weight="700" fill="#4055E8">visual storyteller.</text><text x="60" y="380" font-size="20" fill="#17191D" opacity=".6">Selected work from the last five years.</text>`;
  const cols = ["#D9DEF7", "#EADFD3", "#D3E6DD", "#EBD3D3", "#DCD3EB", "#E8E6D0"];
  cols.forEach((c, i) => {
    const x = 60 + (i % 2) * 560;
    const y = 450 + Math.floor(i / 2) * 270;
    b += `<rect x="${x}" y="${y}" width="520" height="230" rx="18" fill="${c}"/><text x="${x + 24}" y="${y + 200}" font-size="18" font-weight="700" fill="#17191D">Project ${String(i + 1).padStart(2, "0")}</text>`;
  });
  return wrap(1200, 1300, b);
}

function moodboard() {
  const c = ["#4055E8", "#EEF0FF", "#17191D", "#D9DEF7", "#27845B", "#F1F2F3"];
  let b = `<rect width="1200" height="800" fill="#FAFAF8"/>`;
  const cells: [number, number, number, number][] = [[40, 40, 420, 340], [480, 40, 300, 160], [480, 220, 300, 160], [800, 40, 360, 220], [800, 280, 360, 100], [40, 400, 280, 360], [340, 400, 440, 360], [800, 400, 360, 360]];
  cells.forEach((r, i) => (b += `<rect x="${r[0]}" y="${r[1]}" width="${r[2]}" height="${r[3]}" rx="18" fill="${c[i % c.length]}"/>`));
  return wrap(1200, 800, b);
}

function pdf(title: string, lines: string[]) {
  const t = (s: string) => s.replace(/[()\\]/g, "\\$&");
  const content = `BT /F1 24 Tf 60 730 Td (${t(title)}) Tj ET\n` + lines.map((l, i) => `BT /F1 12 Tf 60 ${690 - i * 22} Td (${t(l)}) Tj ET`).join("\n");
  const objs = [
    "<< /Type /Catalog /Pages 2 0 R >>",
    "<< /Type /Pages /Kids [3 0 R] /Count 1 >>",
    "<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Contents 4 0 R /Resources << /Font << /F1 5 0 R >> >> >>",
    `<< /Length ${content.length} >>\nstream\n${content}\nendstream`,
    "<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>",
  ];
  let out = "%PDF-1.4\n";
  const offs: number[] = [];
  objs.forEach((o, i) => {
    offs.push(out.length);
    out += `${i + 1} 0 obj\n${o}\nendobj\n`;
  });
  const x = out.length;
  out += `xref\n0 ${objs.length + 1}\n0000000000 65535 f \n` + offs.map((o) => String(o).padStart(10, "0") + " 00000 n \n").join("") + `trailer\n<< /Size ${objs.length + 1} /Root 1 0 R >>\nstartxref\n${x}\n%%EOF`;
  return Buffer.from(out, "latin1");
}

export function renderSeed(key: string): { body: Buffer; mime: string } | null {
  const k = key.replace(/^seed:/, "");
  const svg = (s: string) => ({ body: Buffer.from(s), mime: "image/svg+xml" });
  const aurora = { brand: "Aurora Studio", nav: ["Work", "Services", "Journal", "Contact"], ink: "#1B1F3B", accent: "#6B5BE2", cta: "Let's talk", cards: [["Brand strategy", "Positioning that travels."], ["Web design", "Sites that feel considered."], ["Product", "From concept to launch."]] as [string, string][], phone: true };
  switch (k) {
    case "aurora-1":
      return svg(website({ ...aurora, bg: "#F6F4EF", heroBg: "#E6E1F7", h1: ["We design brands", "that glow."], sub: "A small studio crafting identities and websites.", gap: 36, h1Size: 54 }));
    case "aurora-2":
      return svg(website({ ...aurora, bg: "#FBFAF7", heroBg: "#EFEBFB", h1: ["We design brands", "that glow."], sub: "A small studio crafting identities and websites.", gap: 90, h1Size: 66 }));
    case "brand-1":
      return svg(brand({ name: "Carter & Co", colors: ["#1F3A5F", "#E07A5F", "#3D405B", "#81B29A", "#F2CC8F"], v2: false }));
    case "brand-2":
      return svg(brand({ name: "Carter & Co", colors: ["#1F3A5F", "#C8553D", "#2E3047", "#6FA58B", "#EBC56F"], v2: true }));
    case "shop-1":
      return svg(shop({ v2: false }));
    case "shop-2":
      return svg(shop({ v2: true }));
    case "portfolio-1":
      return svg(portfolio());
    case "moodboard":
      return svg(moodboard());
    default:
      if (k.startsWith("pdf:")) {
        const title = k.slice(4);
        return { body: pdf(title, ["Draftly demo document.", "This file is generated on demand for the seeded demo workspace.", "", "Upload your own files to replace demo content."]), mime: "application/pdf" };
      }
      return null;
  }
}
