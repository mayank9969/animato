import Link from "next/link";
import { redirect } from "next/navigation";
import { AuthLayout } from "@/components/AuthLayout";
import { SignupForm } from "@/components/AuthForms";
import { getCurrentUser } from "@/lib/auth";

export default async function SignupPage({ searchParams }: { searchParams: Promise<{ email?: string; name?: string }> }) {
  const u = await getCurrentUser();
  if (u) redirect(u.onboarded ? (u.accountType === "client" ? "/portal" : "/dashboard") : "/onboarding");
  const sp = await searchParams;
  return (
    <AuthLayout title="Create your account" subtitle={sp.email ? "You've been invited. Sign up with this email to open the shared project." : "Start collecting clearer feedback in minutes."} footer={<>Already have an account? <Link className="font-medium text-accent hover:underline" href="/login">Sign in</Link></>}>
      <SignupForm email={sp.email} name={sp.name} />
    </AuthLayout>
  );
}
