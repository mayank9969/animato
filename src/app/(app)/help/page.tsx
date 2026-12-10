import { requireStaff } from "@/lib/auth";
import { HelpView } from "@/components/Help";

export default async function Page() {
  await requireStaff();
  return <HelpView />;
}
