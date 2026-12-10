import { createContext, useCallback, useContext, useEffect, useRef, useState, type ReactNode } from "react";
import { LoginForm, SignupForm } from "@/components/AuthForms";
import { Icon } from "./Icon";
import { Logo } from "./ui";

type Mode = "signup" | "login";
type Ctx = {
  openSignup: (plan?: string) => void;
  openLogin: () => void;
  notify: (message: string) => void;
};

const AppCtx = createContext<Ctx | null>(null);

export function useApp() {
  const c = useContext(AppCtx);
  if (!c) throw new Error("useApp must be used inside AppProvider");
  return c;
}

export function AppProvider({ children }: { children: ReactNode }) {
  const [modal, setModal] = useState<{ mode: Mode; plan?: string } | null>(null);
  const [toast, setToast] = useState<string | null>(null);
  const toastTimer = useRef<number | undefined>(undefined);

  const notify = useCallback((message: string) => {
    setToast(message);
    window.clearTimeout(toastTimer.current);
    toastTimer.current = window.setTimeout(() => setToast(null), 3200);
  }, []);

  const openSignup = useCallback((plan?: string) => setModal({ mode: "signup", plan }), []);
  const openLogin = useCallback(() => setModal({ mode: "login" }), []);

  return (
    <AppCtx.Provider value={{ openSignup, openLogin, notify }}>
      {children}
      {modal && <AuthModal key={modal.mode + (modal.plan ?? "")} {...modal} onClose={() => setModal(null)} onSwitch={(mode) => setModal({ mode })} />}
      <div aria-live="polite" className="pointer-events-none fixed inset-x-0 bottom-5 z-[70] flex justify-center px-4">
        {toast && (
          <div className="modal-in pointer-events-auto rounded-lg bg-ink px-4 py-2.5 text-sm font-medium text-white shadow-card">
            {toast}
          </div>
        )}
      </div>
    </AppCtx.Provider>
  );
}

function AuthModal({
  mode,
  plan,
  onClose,
  onSwitch,
}: {
  mode: Mode;
  plan?: string;
  onClose: () => void;
  onSwitch: (mode: Mode) => void;
}) {
  const dialogRef = useRef<HTMLDivElement>(null);
  const isSignup = mode === "signup";

  useEffect(() => {
    dialogRef.current?.querySelector("input")?.focus();
    const onKey = (event: KeyboardEvent) => {
      if (event.key === "Escape") onClose();
    };
    document.addEventListener("keydown", onKey);
    const previousOverflow = document.body.style.overflow;
    document.body.style.overflow = "hidden";
    return () => {
      document.removeEventListener("keydown", onKey);
      document.body.style.overflow = previousOverflow;
    };
  }, [onClose]);

  return (
    <div className="fixed inset-0 z-[60] flex items-end justify-center sm:items-center sm:p-6" role="dialog" aria-modal="true" aria-labelledby="auth-title">
      <button aria-label="Close dialog" className="landing-fade-in absolute inset-0 bg-ink/40" onClick={onClose} tabIndex={-1} />
      <div ref={dialogRef} className="modal-in relative w-full max-w-[420px] rounded-t-2xl border border-line bg-paper p-6 shadow-frame sm:rounded-2xl sm:p-8">
        <button onClick={onClose} aria-label="Close" className="absolute right-4 top-4 grid h-8 w-8 place-items-center rounded-md text-slate hover:bg-mist">
          <Icon name="close" size={18} />
        </button>
        <Logo />
        <h2 id="auth-title" className="mt-6 text-2xl font-semibold tracking-tight">{isSignup ? "Start for free" : "Welcome back"}</h2>
        {isSignup && plan && <p className="mt-2 text-sm text-slate">Explore the {plan} plan after creating your account.</p>}
        <div className="mt-5">{isSignup ? <SignupForm /> : <LoginForm />}</div>
        <p className="mt-4 text-center text-sm text-slate">
          {isSignup ? "Already have an account? " : "New to Draftly? "}
          <button type="button" onClick={() => onSwitch(isSignup ? "login" : "signup")} className="font-medium text-cobalt hover:underline">
            {isSignup ? "Log in" : "Start for free"}
          </button>
        </p>
      </div>
    </div>
  );
}
