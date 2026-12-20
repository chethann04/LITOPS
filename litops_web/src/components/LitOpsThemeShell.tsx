"use client";

import React, { useCallback, useSyncExternalStore } from "react";

interface LitOpsThemeShellProps {
  children: React.ReactNode;
}

const THEME_STORAGE_KEY = "litops_dark_theme";
const THEME_EVENT = "litops-theme-change";

function subscribeTheme(callback: () => void) {
  window.addEventListener("storage", callback);
  window.addEventListener(THEME_EVENT, callback);
  return () => {
    window.removeEventListener("storage", callback);
    window.removeEventListener(THEME_EVENT, callback);
  };
}

function getThemeSnapshot(): boolean {
  try {
    return window.localStorage.getItem(THEME_STORAGE_KEY) === "true";
  } catch {
    return false;
  }
}

function getThemeServerSnapshot(): boolean {
  return false;
}

export function LitOpsThemeShell({ children }: LitOpsThemeShellProps) {
  const darkTheme = useSyncExternalStore(
    subscribeTheme,
    getThemeSnapshot,
    getThemeServerSnapshot,
  );

  const toggleTheme = useCallback(() => {
    try {
      const next = !getThemeSnapshot();
      window.localStorage.setItem(THEME_STORAGE_KEY, String(next));
      window.dispatchEvent(new Event(THEME_EVENT));
    } catch {
      // Ignore storage failures
    }
  }, []);

  return (
    <div
      className={`${darkTheme ? "theme-dark" : ""} min-h-screen flex flex-col transition-colors duration-200`}
      style={{ backgroundColor: "var(--bg-phone)", color: "var(--text-primary)" }}
    >
      {/* Editorial Brand Header */}
      <header
        className="sticky top-0 z-30 border-b backdrop-blur-md"
        style={{
          borderColor: "var(--border-soft)",
          backgroundColor: darkTheme
            ? "rgba(11, 11, 13, 0.85)"
            : "rgba(246, 246, 248, 0.85)",
        }}
      >
        <div className="max-w-5xl mx-auto px-5 py-3 flex items-center justify-between gap-4">
          <div className="flex items-center gap-2.5 min-w-0">
            <span
              className="w-2.5 h-2.5 rounded-full shrink-0"
              style={{ backgroundColor: "var(--accent-dark)" }}
            />
            <span className="text-[11px] font-extrabold tracking-[0.11em] uppercase truncate">
              THE LITERARY CLUB · MCE
            </span>
          </div>

          <div className="flex items-center gap-2.5 shrink-0">
            <span
              className="hidden sm:inline text-[10px] font-semibold tracking-wider uppercase"
              style={{ color: "var(--text-muted)" }}
            >
              LITOPS · WEB
            </span>
            <button
              type="button"
              onClick={toggleTheme}
              aria-label="Toggle color theme"
              className="px-3.5 py-1.5 rounded-full surface-card text-[11.5px] font-semibold cursor-pointer transition-all duration-200 hover:opacity-90 active:scale-95"
            >
              {darkTheme ? "Dark Theme" : "Light Theme"}
            </button>
          </div>
        </div>
      </header>

      {/* Main Content */}
      <main className="ios-enter flex-1 max-w-5xl w-full mx-auto px-5 pt-6 pb-28">
        {children}
      </main>

      {/* Bottom Fade Mask + Frosted Glassmorphism Dock */}
      <div
        className="fixed left-0 right-0 bottom-0 h-[68px] pointer-events-none z-20"
        style={{ background: "var(--fade-bottom)" }}
      />
      <div className="fixed bottom-4 left-1/2 -translate-x-1/2 z-30 flex items-center gap-2 px-4">
        <nav
          aria-label="LITOPS Quick Dock"
          className="glass-surface h-[54px] px-4 rounded-full flex items-center gap-3 text-[12px] font-semibold"
        >
          <span
            className="px-3 py-1.5 rounded-full"
            style={{
              color: "var(--ios-blue)",
              backgroundColor: darkTheme
                ? "rgba(255, 255, 255, 0.14)"
                : "rgba(0, 0, 0, 0.08)",
            }}
          >
            Dashboard
          </span>
          <a
            href="#supabase-sync"
            className="px-2.5 py-1.5 rounded-full transition opacity-80 hover:opacity-100"
          >
            Tasks
          </a>
          <a
            href="https://supabase.com/docs/guides/auth/server-side/nextjs"
            target="_blank"
            rel="noopener noreferrer"
            className="px-2.5 py-1.5 rounded-full transition opacity-80 hover:opacity-100"
          >
            Docs
          </a>
        </nav>
        <a
          href="#supabase-sync"
          title="Quick Action"
          className="glass-surface w-[54px] h-[54px] rounded-full flex items-center justify-center font-bold text-lg transition-transform duration-200 hover:-translate-y-0.5 active:scale-90"
          style={{ color: "var(--ios-blue)" }}
        >
          ···
        </a>
      </div>
    </div>
  );
}
