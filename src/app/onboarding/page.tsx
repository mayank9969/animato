import { redirect } from "next/navigation";
import { AuthLayout } from "@/components/AuthLayout";
import { OnboardingForm } from "@/components/AuthForms";
import { getCurrentUser } from "@/lib/auth";

export default async function OnboardingPage() {
  const u = await getCurrentUser();
  if (!u) redirect("/login");
  if (u.onboarded) redirect(u.accountType === "client" ? "/portal" : "/dashboard");
  return (
    <AuthLayout title={`Welcome, ${u.name.split(" ")[0]}`} subtitle="Tell us how you'll use Draftly.">
      <OnboardingForm name={u.name} />
    </AuthLayout>
  );
}
