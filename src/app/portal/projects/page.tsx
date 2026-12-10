import { requireClient } from "@/lib/auth";
import { ProjectsView } from "@/components/views";

export default async function Page({ searchParams }: { searchParams: Promise<{ q?: string }> }) {
  const { q } = await searchParams;
  return <ProjectsView user={await requireClient()} scope="all" q={q} mode="projects" />;
}
