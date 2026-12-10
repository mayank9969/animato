import { requireStaff } from "@/lib/auth";
import { ProjectsView } from "@/components/views";

export default async function Page({ searchParams }: { searchParams: Promise<{ q?: string }> }) {
  const { q } = await searchParams;
  return <ProjectsView user={await requireStaff()} scope="workspace" q={q} mode="projects" />;
}
