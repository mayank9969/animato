import { Card, PageHeader } from "@/components/ui";

const FAQ: [string, string][] = [
  ["How do clients leave feedback?", "Open a project and go to Preview & Feedback. Click anywhere on the latest preview to drop a numbered pin and write a comment. Pins are stored as percentages of the image, so they stay in place at any screen size."],
  ["Can clients annotate any live website?", "No. Draftly annotates uploaded images (PNG, JPG, WEBP, GIF). For a website, upload a full-page screenshot of the page you want reviewed."],
  ["What happens to feedback when I upload a new version?", "Comments stay attached to the version they were made on. New versions start with a clean preview; older versions remain viewable as read-only history."],
  ["How does approval work?", "Submit the latest revision for approval. The client sees Approve design and Request changes. Approval is always an explicit action and records who approved, which revision and when."],
  ["Who can see my files?", "Clients only see files you explicitly share with them. Internal files stay private to your team."],
  ["How do I invite a client or teammate?", "Invite clients from a project (Invite client). Invite teammates from Team. If no account exists yet you'll get a sign-up link to share — email delivery isn't configured in this environment."],
];

export function HelpView() {
  return (
    <div className="max-w-3xl">
      <PageHeader title="Help Centre" text="Quick answers about working with Draftly." />
      <Card className="divide-y divide-line">
        {FAQ.map(([q, a]) => (
          <details key={q} className="group px-5 py-4">
            <summary className="cursor-pointer list-none text-sm font-semibold marker:hidden">{q}</summary>
            <p className="mt-2 text-sm text-muted">{a}</p>
          </details>
        ))}
      </Card>
      <Card className="mt-6 p-5">
        <h2 className="text-sm font-semibold">Demo accounts</h2>
        <p className="mt-1 text-sm text-muted">Seeded demo accounts all use the password <code className="rounded bg-subtle px-1">draftly-demo</code>:</p>
        <ul className="mt-2 space-y-1 text-sm text-muted">
          <li><strong className="text-ink">maya@draftly.demo</strong> — studio owner (Northlight Studio)</li>
          <li><strong className="text-ink">jonas@draftly.demo</strong> — creator with access to selected projects</li>
          <li><strong className="text-ink">olivia@draftly.demo</strong> — client of Aurora Studio Website</li>
          <li><strong className="text-ink">alex@draftly.demo</strong> — owner of a separate workspace (isolation check)</li>
        </ul>
      </Card>
    </div>
  );
}
