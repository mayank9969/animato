import { notFound } from "next/navigation";
import { requireClient } from "@/lib/auth";
import { ProjectPage } from "@/components/ProjectPage";

export default async function Page({ params, searchParams }: { params: Promise<{ id: string }>; searchParams: Promise<Record<string, string | undefined>> }) {
  const user = await requireClient();
  const [{ id }, sp] = await Promise.all([params, searchParams]);
  const el = await ProjectPage({ user, id, sp });
  if (!el) notFound();
  return el;
}
