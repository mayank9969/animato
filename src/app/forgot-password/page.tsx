import Link from "next/link";
import { AuthLayout } from "@/components/AuthLayout";
import { ForgotForm } from "@/components/AuthForms";

export default function ForgotPasswordPage() {
  return (
    <AuthLayout title="Reset your password" subtitle="Enter your email and we'll create a reset link." footer={<Link className="font-medium text-accent hover:underline" href="/login">Back to sign in</Link>}>
      <ForgotForm />
    </AuthLayout>
  );
}
