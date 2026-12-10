"use client";

import { AppProvider } from "./components/AppProvider";
import { FAQ } from "./components/FAQ";
import { Features } from "./components/Features";
import { FinalCTA } from "./components/FinalCTA";
import { Footer } from "./components/Footer";
import { Hero } from "./components/Hero";
import { HowItWorks } from "./components/HowItWorks";
import { Nav } from "./components/Nav";
import { Pricing } from "./components/Pricing";
import { Problem } from "./components/Problem";
import { Showcase } from "./components/Showcase";
import { Testimonials } from "./components/Testimonials";

export default function App() {
  return (
    <div className="draftly-landing">
      <AppProvider>
        <a href="#features" className="sr-only focus:not-sr-only focus:fixed focus:left-4 focus:top-4 focus:z-[100] focus:rounded-md focus:bg-ink focus:px-3 focus:py-2 focus:text-sm focus:text-white">
          Skip to content
        </a>
        <Nav />
        <main>
          <Hero />
          <Problem />
          <Features />
          <HowItWorks />
          <Showcase />
          <Pricing />
          <Testimonials />
          <FAQ />
          <FinalCTA />
        </main>
        <Footer />
      </AppProvider>
    </div>
  );
}
