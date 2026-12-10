import { requireStaff } from "@/lib/auth";
import { FilesView } from "@/components/views";

export default async function Page() {
  return <FilesView user={await requireStaff()} scope="workspace" />;
}
