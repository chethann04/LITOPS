import { cookies } from "next/headers";
import { createClient } from "@/utils/supabase/server";
import { LitOpsThemeShell } from "@/components/LitOpsThemeShell";

interface TodoRow {
  id: number | string;
  name: string;
  completed?: boolean;
  created_at?: string;
}

export const dynamic = "force-dynamic";

export default async function Page() {
  let todos: TodoRow[] = [];
  let errorMessage: string | null = null;
  const hasEnv =
    Boolean(process.env.NEXT_PUBLIC_SUPABASE_URL) &&
    Boolean(process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY);

  if (!hasEnv) {
    errorMessage =
      "NEXT_PUBLIC_SUPABASE_URL and NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY are not configured in this environment.";
  } else {
    try {
      const cookieStore = await cookies();
      const supabase = createClient(cookieStore);
      const { data, error } = await supabase
        .from("todos")
        .select("*")
        .order("created_at", { ascending: false })
        .limit(50);

      if (error) {
        errorMessage = error.message;
      } else {
        todos = (data as TodoRow[]) ?? [];
      }
    } catch (err) {
      errorMessage = err instanceof Error ? err.message : "Failed to connect to Supabase";
    }
  }

  const statusTone = errorMessage ? "status-amber" : "status-green";
  const statusLabel = errorMessage ? "Schema Pending" : "Connected";

  return (
    <LitOpsThemeShell>
      {/* Hero Greeting Header */}
      <div className="flex flex-wrap items-start justify-between gap-4 mb-5">
        <div>
          <div className="flex items-center gap-2 mb-1">
            <span
              className="text-[11px] font-bold uppercase tracking-[0.08em]"
              style={{ color: "var(--text-muted)" }}
            >
              Supabase SSR Console
            </span>
            <span className={`status-chip ${statusTone}`}>
              <span
                className="w-1.5 h-1.5 rounded-full"
                style={{
                  backgroundColor: errorMessage ? "var(--amber-fg)" : "var(--green-fg)",
                }}
              />
              {statusLabel}
            </span>
          </div>
          <h1 className="text-[26px] font-bold tracking-tight-pro leading-tight">
            LITOPS Web Operations
          </h1>
          <p className="text-[13px] mt-1" style={{ color: "var(--text-secondary)" }}>
            Editorial Monochrome web portal synced to The Literary Club Supabase backend.
          </p>
        </div>

        <a
          href="https://supabase.com/docs/guides/auth/server-side/nextjs"
          target="_blank"
          rel="noopener noreferrer"
          className="px-4 py-2.5 rounded-full pill-dark text-[12.5px] font-semibold shadow-sm transition hover:opacity-90"
        >
          Supabase SSR Docs
        </a>
      </div>

      {/* 3-Column Surface Strip */}
      <div className="surface-strip grid grid-cols-3 py-3.5 px-3 text-center mb-5">
        <div>
          <div className="text-[18px] font-bold tabular">{todos.length}</div>
          <div className="text-[11px]" style={{ color: "var(--text-secondary)" }}>
            tasks loaded
          </div>
        </div>
        <div className="border-x" style={{ borderColor: "var(--border-soft)" }}>
          <div
            className="text-[18px] font-bold tabular"
            style={{ color: errorMessage ? "var(--amber-fg)" : "var(--green-fg)" }}
          >
            {errorMessage ? "Notice" : "Live"}
          </div>
          <div className="text-[11px]" style={{ color: "var(--text-secondary)" }}>
            SSR status
          </div>
        </div>
        <div>
          <div className="text-[18px] font-bold tabular">v2.4</div>
          <div className="text-[11px]" style={{ color: "var(--text-secondary)" }}>
            design system
          </div>
        </div>
      </div>

      {/* Live Supabase Todos Card */}
      <section id="supabase-sync" className="surface-card p-5">
        <div className="flex items-center justify-between gap-3 mb-4">
          <div>
            <h2 className="text-[15px] font-bold tracking-tight">
              Club Tasks &amp; Operational Todos
            </h2>
            <p className="text-[12px]" style={{ color: "var(--text-secondary)" }}>
              Realtime records queried via Next.js App Router + Supabase SSR
            </p>
          </div>
          <span className="status-chip status-blue">
            <span
              className="w-1.5 h-1.5 rounded-full"
              style={{ backgroundColor: "var(--blue-fg)" }}
            />
            Inter · Tabular
          </span>
        </div>

        {errorMessage ? (
          <div
            className="p-4 rounded-[18px] border space-y-3"
            style={{
              backgroundColor: "var(--amber-bg)",
              borderColor: "var(--border-soft)",
            }}
          >
            <div
              className="text-[13px] font-bold flex items-center gap-2"
              style={{ color: "var(--amber-fg)" }}
            >
              Database Table Notice
            </div>
            <p className="text-[12.5px] leading-relaxed" style={{ color: "var(--text-primary)" }}>
              {errorMessage}
            </p>
            <pre
              className="surface-subtle p-3.5 text-[11.5px] font-mono overflow-x-auto leading-relaxed"
              style={{ color: "var(--text-primary)" }}
            >{`CREATE TABLE todos (
  id BIGSERIAL PRIMARY KEY,
  name TEXT NOT NULL,
  completed BOOLEAN DEFAULT false,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

INSERT INTO todos (name) VALUES
('Setup Next.js web application'),
('Connect Supabase SSR helpers'),
('Secure user authentication & sessions');`}</pre>
          </div>
        ) : todos.length === 0 ? (
          <div
            className="py-10 text-center rounded-[18px] border-[1.5px] border-dashed"
            style={{ borderColor: "var(--border-strong)" }}
          >
            <p className="text-[13.5px] font-bold">No todos found</p>
            <p className="text-[12px] mt-1" style={{ color: "var(--text-secondary)" }}>
              Insert a row into the Supabase todos table to see it rendered here.
            </p>
          </div>
        ) : (
          <ul className="space-y-2.5">
            {todos.map((todo) => (
              <li
                key={todo.id}
                className="surface-subtle px-4 py-3 flex items-center justify-between gap-3"
              >
                <div className="flex items-center gap-3 min-w-0">
                  <span
                    className="w-6 h-6 rounded-full pill-dark flex items-center justify-center text-[11px] font-bold shrink-0"
                  >
                    {todo.completed ? "✓" : "•"}
                  </span>
                  <span className="text-[13px] font-semibold truncate">{todo.name}</span>
                </div>
                <span
                  className="text-[11px] font-mono tabular shrink-0"
                  style={{ color: "var(--text-muted)" }}
                >
                  #{todo.id}
                </span>
              </li>
            ))}
          </ul>
        )}
      </section>
    </LitOpsThemeShell>
  );
}
