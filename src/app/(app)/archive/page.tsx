import { requireStaff } from "@/lib/auth";
import { ProjectsView } from "@/components/views";

export default async function Page() {
  return <ProjectsView user={await requireStaff()} scope="workspace" mode="archive" />;
}
