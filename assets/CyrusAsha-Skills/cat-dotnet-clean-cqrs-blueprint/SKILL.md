---
name: cat-dotnet-clean-cqrs-blueprint
description: Use when scaffolding or reviewing a .NET / ASP.NET Core solution in the layered "Clean Architecture + CQRS (MediatR)" house style, or when adding a project, feature, handler, EF configuration, log event, test or doc to such a repo. It is a roadmap of rules and options — not a template to copy verbatim from one codebase.
version: 2.3.0
author: Hamzeh Asadi (CyrusAsha Technology)
license: MIT
metadata:
  hermes:
    tags: [dotnet, aspnetcore, clean-architecture, cqrs, mediatr, ef-core, serilog, source-generated-logging, xunit, playwright]
    related_skills: [hermes-agent-skill-authoring, test-driven-development, systematic-debugging]
    derived_from: a real ASP.NET Core solution of this style (rules verified against its code, 2026-12)
    scope: guide — apply the MUST rules, decide the CHOOSE options per project
---

# CAT | .NET Clean Architecture + CQRS - a roadmap

This skill was distilled from one real ASP.NET Core codebase, but it is a **guide, not a clone**.
It separates two kinds of knowledge:

| Column | Meaning | Your job |
|---|---|---|
| **MUST** (§1–§3, §5) | Conventions that make this style work — layering, CQRS shape, source-generated logging, three mirrored test suites, docs placement. | Copy them into every project that claims this style. |
| **CHOOSE** (§4) | Decisions the reference project made for its own domain and its own team. | Decide per project. Take them as options, never as requirements. |

If an item is not clearly in the MUST list, treat it as CHOOSE and decide deliberately (or ask the owner).

## 0. When to use

- Starting a new .NET / ASP.NET Core solution that should follow this layered CQRS style.
- Adding a project, feature, handler, EF configuration, log event, test or doc to an existing repo of this style and you need to know where it goes and what shape it takes.
- Reviewing such a repo for drift from the style.

Not for one-off scripts, standalone libraries, non-.NET work, or repos that already have their own established conventions — follow those instead.

### 0.1 MUST — paths are never assumed, invented, or absolute

This skill contains no machine-specific absolute paths and must never gain any. Every path in it is relative to a repo root (`<Root>/`) or written with placeholders (`<SolutionName>`, `<Short>`, `<Project>`, `<AggName>`).

**Before scaffolding, reviewing, or modifying anything, stop and ask the user — fully, in one round — for every path the work depends on:**

1. The repo root folder (`<Root>`) — where the `.sln` lives, or should live.
2. The solution name and the project short name (`<SolutionName>`, `<Short>`) — they name every csproj and test suite.
3. Whether the `Src/` + `Test/` + `Docs/Docs/` layout of §1 already exists, or the repo deviates from it — and if it deviates, what its actual layout is.
4. Where the target folders for the task live when they are not the defaults (e.g. where a plan goes, where `check-test-mirror.ps1` should sit).

Then verify each answer against the actual file system (`Test-Path` / `ls`) before using it — never build on a path you have not confirmed exists. If the repo does not exist yet, ask where to create it and confirm before creating anything.

**Rules that hold for the whole session:**

- Never hard-code a machine-specific absolute path (drive letters, `C:\Users\…`, `/home/…`) into code, csproj, docs, scripts, `// NOTE:` comments, or chat output.
- In commands, docs, and answers, express every path relative to the repo root (`Src/Core/…`, `Test/<Short>.UnitTests/…`) or with the placeholders above.
- Run scripts from the repo root and rely on their relative defaults (`-Root`, `-SrcDir`, `-TestDir`); pass an explicit absolute path only when the user gave it, and echo it back before using it.
- If you inherit an absolute path from a session, an env var, or a prior file, resolve it to its repo-relative form before writing it anywhere durable.

---

## 1. MUST — solution shape and layering

```
<Root>/
  <SolutionName>.sln
  global.json                       # pin the SDK, rollForward latestMinor
  Directory.Packages.props          # Central Package Management: all versions pinned here
  AGENTS.md                         # agent + contributor rules (see §5)
  Src/
    Core/<Short>.Domain/                    # no project refs
    Core/<Short>.Application/               # -> Domain, SharedKernel
    Shared/<Short>.SharedKernel/            # no refs (logging + cross-cutting helpers)
    Infrastructure/<Short>.Persistence/     # -> Application, Domain
    Infrastructure/<Short>.Infrastructure/  # -> Application
    Presentation/<Short>.Mvc/               # -> Persistence, Infrastructure  (composition root: Program.cs)
  Test/
    <Short>.UnitTests/                      # -> Domain, Application, SharedKernel
    <Short>.IntegrationTests/               # -> Persistence, Infrastructure, Mvc (WebApplicationFactory)
    <Short>.E2ETests/                       # Playwright + xUnit against a real running server
  Docs/
    Docs/                                   # docs tree itself (§3)
    Docs/Docs.csproj                        # empty stub, keeps the folder in the solution
```

- **Six** production projects, not five: `SharedKernel` is first-class, not a folder inside Application.
- Dependency direction is one-way and enforced by ProjectReferences. `Domain` and `SharedKernel` reference nothing.
- Library projects that need ASP.NET Core types use `<FrameworkReference Include="Microsoft.AspNetCore.App" />` — typically Application, Persistence and Infrastructure. Keep `SharedKernel` a plain class library, and don't add the framework reference to projects that only need the BCL.
- Solution folders: `Src`, `Test`, `Core`, `Shared`, `Infrastructure`, `Presentation`, `Docs`.
- Every csproj: `ImplicitUsings=enable`, `Nullable=enable`; test projects add `IsTestProject=true`, `IsPackable=false`.
- `Docs/Docs/Docs.csproj` is an `Microsoft.NET.Sdk` stub with `EnableDefaultCompileItems=false`, `<None Include="**\*" />`, `IsPackable=false`. Nothing compiles; the folder stays browsable.

### Layer responsibilities

| Project | Holds | Must not hold |
|---|---|---|
| Domain | Entities, enums, domain exceptions, small value-less helpers | EF, HTTP, logging sinks, dependencies on other layers, Value Objects by default |
| Application | Abstractions (`Contracts/{Application,Infrastructure,Persistence}`), MediatR features, DTOs, application services | EF `DbContext`, gateway/HTTP clients, controllers |
| Persistence | `DbContext`, one configuration per entity, repositories, migrations, DI | business rules |
| Infrastructure | External services: payments, email, SMS, files, captcha, hashing, slugging | business rules, DTO shaping for the UI |
| Presentation | Controllers / page models / endpoints, views, middleware, filters, composition root | business logic |
| SharedKernel | Logging event files + small cross-cutting helpers | references to any other project |

DI entry points are static extension classes named after their project: `AddPersistenceServices(IConfiguration)`, `AddApplicationServices()`, `AddInfrastructureServices(IConfiguration)`. The composition root calls them in that order.

---

## 2. MUST — CQRS and the request pipeline

- **All business logic lives in MediatR handlers**, never in controllers, page models, endpoints, or views.
- One file per use case: `Features/<AggName>/{Commands|Queries}/<UseCase>/<UseCase>Command.cs` containing the request **and** its handler (`IRequest` / `IRequest<T>` + `IRequestHandler<,>`). Do not split command and handler into two files.
- Entry points stay thin: build command/query → `_mediator.Send(...)` → return view / redirect / JSON / status.
- Handlers return **typed DTOs**, never domain entities. DTOs live in `Contracts/Application/Dtos/` (or next to their feature when the repo already does that — match the repo).
- Validation (see §4): choose one mechanism and keep it there. DataAnnotations on commands/DTOs for binding, plus explicit guard clauses in the handler throwing domain exceptions. If FluentValidation is deliberately installed with a pipeline behavior, do not duplicate those checks in the handler.
- Before writing a new handler, open a sibling in the same aggregate and match its pattern exactly (naming, cancellation token flow, logging, error handling).
- Domain exceptions are for distinct business-rule violations; don't invent one per code path.

---

## 3. MUST — the two project-wide invariants

### 3.1 Logging is source-generated, always

**Rule.** Every log statement in new code is a `[LoggerMessage]` source-generated extension method. No `_logger.LogInformation("Order {Id} paid", id)` string calls in new code. Legacy calls in existing code are left alone unless the task requires touching them.

**Shape.** Keep event ids and log methods together, one file per area, in `SharedKernel/Logging/`:

```
SharedKernel/Logging/
  AppLogEvents.cs                  # general lifecycle + exception events
  <Area>AppLogEvents.cs            # one file per business area
  _IdsGuide.txt                    # canonical registry of which block belongs to which area
```

File and class names line up one-to-one: `<Area>AppLogEvents.cs` holds `public static partial class <Area>LogEvents` **and** the `<Area>EventIds` block for that area's ids. Both are `partial` classes spread across those files — the sample below shows their shape, not one giant file:

```csharp
public static partial class EventIds
{
    public static partial class OrderEventIds
    {
        public const int OrderCreated = 3001;
    }
}

public static partial class OrdersLogEvents
{
    [LoggerMessage(EventId = EventIds.OrderEventIds.OrderCreated, Level = LogLevel.Information,
                   Message = "Order {OrderId} created for user {UserId}")]
    public static partial void OrderCreated(this ILogger logger, long orderId, long userId);
}
```

**Rules that the generator and reviewers actually enforce**

- Template placeholders must match the parameter names exactly (the generator binds by name); a mismatch is a compile error, not a silent hole.
- One contiguous numeric block per area so ids never collide across areas; record every block in `_IdsGuide.txt` the moment you open it.
- Generic entity events — `NotFound`, `Created`, `Updated`, `Deleted`, `NoEntitiesFound`, `ValidationFailed`, `OperationFailed`, `AccessDenied` — live **once** in the general block. Do not re-create a per-area copy.
- Infrastructure and third-party-service loggers are strongly typed per service class (`ILogger<PaymentGatewayService>`, `ILogger<EmailSender>`), never the bare `ILogger` — a shared logger loses the category name that makes filtering possible.
- Event ids are stable. Never renumber a shipped id; retire it with a comment instead.
- Serilog sinks are configured inline in `Program.cs` (console + async rolling JSON file). If there is no `Serilog` configuration section, `ReadFrom.Configuration(...)` is a no-op — keep the call if you like, but do not expect appsettings to change behaviour.

The concrete ranges are **examples of the blocking idea**, not a required numbering: the reference repo keeps cross-cutting events low (General 100–199, Exceptions 500–599) and gives every business area one contiguous block of its own (2000+, 3000+, 4000+, …). Keep the shape — reserve a low block for cross-cutting concerns, one block per business area, everything recorded in `_IdsGuide.txt` — and choose numbers that fit your own areas.

### 3.2 Tests are exactly three suites with mirrored paths

**Rule.** Tests never live inside `Src/` — a test file in a production project compiles into the production assembly. There are exactly three test projects under `Test/`; never per-production-project test projects (`Test/<Short>.Application.Tests`, …).

```
Test/
  <Short>.UnitTests/         -> Domain, Application, SharedKernel
  <Short>.IntegrationTests/  -> Persistence, Infrastructure, Mvc (WebApplicationFactory)
  <Short>.E2ETests/          -> Playwright + xUnit against a real server
```

**Mirroring formula (no exceptions):**

```
Src/<Layer>/<Project>/<RelativePath>/<FileName>.cs
  ->  Test/<Suite>/<Project>/<RelativePath>/<FileName>Tests.cs
```

- The production project name becomes a **folder**; the relative path is copied exactly. Never insert `Unit/`, `Handlers/`, `Tests/`, `Agg/` or any other extra folder.
- The namespace mirrors the folder (`<Suite>.<Project>.<RelPath dots>`), and each test csproj sets `<RootNamespace>` to the suite name — that makes the mirror compiler-checked instead of a convention that decays.
- When fully qualifying a production type from test code, write `global::<Short>.…` to avoid the nested-name ambiguity.

| Source | Test |
|---|---|
| `Src/Core/<P>.Domain/Entities/<Aggregate>/<Entity>.cs` | `Test/<P>.UnitTests/<P>.Domain/Entities/<Aggregate>/<Entity>Tests.cs` |
| `Src/Core/<P>.Application/Features/<AggName>/Commands/<UseCase>/<UseCase>Command.cs` | `Test/<P>.UnitTests/<P>.Application/Features/<AggName>/Commands/<UseCase>/<UseCase>CommandTests.cs` |
| `Src/Infrastructure/<P>.Persistence/Repositories/<Aggregate>/<Entity>Repository.cs` | `Test/<P>.IntegrationTests/<P>.Persistence/Repositories/<Aggregate>/<Entity>RepositoryTests.cs` |
| `Src/Presentation/<P>.Mvc/Controllers/<Name>Controller.cs` | `Test/<P>.IntegrationTests/<P>.Mvc/Controllers/<Name>ControllerTests.cs` |

**Supporting rules**

- One test file per source file; command + handler share a file, so the test is `<UseCase>CommandTests.cs` — never `<UseCase>CommandHandlerTests.cs`.
- Move or rename the SUT → move or rename its test in the same change.
- The same SUT may appear in two suites only when the second test sees something the first cannot (e.g. controller unit-tested for command construction, integration-tested for auth/antiforgery). Never duplicate one behaviour across suites.
- **E2E is the one exception** to 1:1 mapping: it is bound to a user flow, not to a file → `Test/<Short>.E2ETests/<Project>/<Area|Controller>/<Scenario>Tests.cs`.
- Stack: xUnit + Shouldly + NSubstitute; `WebApplicationFactory` for integration; SQLite in-memory or Testcontainers for the database. **Never `EFCore.InMemory`** — it ignores query filters and unique indexes, so tests pass against a schema that does not exist.
- Test what can break and matters: business rules, handler guards, EF mappings and query filters, DI wiring. Not getters/setters, DataAnnotations metadata, log event-id constants, or framework behaviour.
- Tests land in the same change as the code they cover — never as a later sweep.
- Don't hard-code suite totals in docs; `dotnet test` counts theory cases, attribute counts do not.

**Executable gate.** The mirror is a script, not a promise: `scripts/check-test-mirror.ps1` (PowerShell 5.1+) walks every `Src/**/*.cs` and reports each file that has no `Test/<Suite>/<Project>/<RelPath>/<File>Tests.cs` in any mirror suite. Copy it unchanged into the repo (e.g. `Tools/`) and run it from the repo root:

```bash
powershell.exe -NoProfile -ExecutionPolicy Bypass -File Tools/check-test-mirror.ps1 -ReportOnly
```

- Default run exits `1` on any unmirrored file — that is the CI mode. `-ReportOnly` prints the same report and exits `0`, for a repo that still carries a backlog.
- `-Allowlist <file>` accepts paths, one per line, relative to the repo root (`#` comments, trailing `/` for a whole folder). Treat it as a burn-down list that may only shrink, never as a place to hide a new file.
- `-IncludeOrphans` also reports test files whose source no longer exists — the check that catches a renamed SUT whose test lagged behind.
- E2E is recognised by the `*E2ETests` flow-suite pattern and excluded from the 1:1 check (flow-bound, not file-bound, above); override with `-FlowSuites` when your suite names differ.
- Never mirrored on purpose: `obj/`, `bin/`, `Migrations/`, `*.Designer.cs`, `*.g.cs`, `*.AssemblyInfo.cs`.
- It only reads the tree — it never creates, moves or deletes files, so it is safe to run at any point.
- Project shape it assumes: `Src/<Layer>/<Project>/…` and `Test/<Suite>/<Project>/…` with a `.csproj` in each suite and project folder; `-SrcDir`, `-TestDir` and `-Root` exist for repos that differ.

### 3.3 Docs and plans have one home

- All docs under `Docs/Docs/<topic>/` (`architecture/`, `database/`, `business/`, `payment/`, `ai/`, …). All plans under `Docs/Docs/Plans/`. Never at the repo root, never inside `Src/`.
- When a plan is implemented, update that plan file instead of writing a second one.
- Docs conflict with code → code wins; report the conflict, don't silently rewrite either side.

---

## 4. CHOOSE — per-project decisions (do not copy blindly)

Each row was a decision the reference project made for itself. Decide it again for every new project, and write the decision down in that project's `AGENTS.md`.

| Decision | Reference project did | What you should do |
|---|---|---|
| **Soft delete** | the same flag implemented twice (`IsDeleted` on some entities, `IsDelete` on others), with a global query filter per configuration | Soft delete is **optional**. Decide whether the domain needs it at all. If yes, pick **one** flag name (`IsDeleted`) and **one** pattern, apply it only to aggregates that actually need history, and add a query filter per entity that has the flag. Never ship two spellings of the same flag. |
| Delete semantics elsewhere | hard delete through `IBaseRepository.DeleteAsync` + `DeleteRange` | Keep hard delete available or not, per project; state it. |
| Audit fields | `CreatedBy/CreatedAt/UpdatedBy/UpdatedAt` stamped in `SaveChanges` overrides from the HTTP user claim | Adopt if you need auditability. If you do, stamp in one place (`OnBeforeSaving`-style override), never in handlers, and keep a `"system"` fallback for seeding/jobs. |
| Base entity shape | `BaseEntity<TKey>`, `BaseEntity : BaseEntity<int>`, `BaseEntityLong` | Choose key types your aggregates need; don't add a third generic base "just in case". |
| Event-id numbering | fixed numeric blocks: a low block for cross-cutting events, one block per business area | Keep blocks, pick numbers that fit your own areas (§3.1). |
| Authentication | cookie auth, no ASP.NET Core Identity, 30-day sliding cookie | Choose per project (Identity, OIDC, JWT). Keep the *rule*: auth is configured once in the composition root and authorization attributes live at the entry point, never in handlers. |
| Antiforgery / CSRF | global `AutoValidateAntiforgeryTokenAttribute` filter | Strongly recommended for cookie-based MVC; opt out deliberately for JSON APIs and use the API's own protection. |
| Session / TempData | distributed memory cache + session-backed TempData | Only if the UI needs it; not a default for API-only work. |
| Validation | DataAnnotations on commands/DTOs for binding shape + explicit guard clauses in the handler for business rules; FluentValidation not added | Choose **one** mechanism and keep it there. If you add FluentValidation, register it as a pipeline behavior and remove the duplicated checks from the handler — never both validating the same rule. |
| Rate limiting | one policy per sensitive flow (sign-in attempts per IP, one-time-code sending per IP), rejection as `429` | Name each policy after the flow it protects (`<Flow>Policy`) and take the limits from your own threat model, not from any example. |
| Local secrets | git-ignored `secrets.json` next to the `.sln`, loaded only in non-production (Development and a custom local/LAN profile), `secrets.example.json` tracked with empty values, fail-fast outside those environments | Reuse the pattern (template in git, real file ignored, startup validation) with **your** secret names and your environment names. Never commit values; never print them — use `[REDACTED]`. |
| Areas / routes | one area per audience or zone (back office, signed-in user panel, public placeholder page), each declared as its own `{area:exists}` route pattern before `default` | Choose the areas your product actually has. Keep the rule: route order is load-bearing — declare specific area routes before the generic default and verify the match order instead of guessing it. |
| UI notifications | one wrapper module over the chosen alert library (`showAlert`, `showSuccessAlert`, `showConfirmDialog`, `showToast`), loaded from a shared partial/view component | Keep the rule anywhere: a single wrapper, documented helpers, one place for defaults. Never call the raw library from a page and never re-implement alerts per view. |
| E2E gating | a custom `[RequiresRunningServerFact]` that sets `Skip` unless `<PROJECT>_E2E_BASEURL` is set; navigation waits on `DOMContentLoaded` | Keep the pattern: skip (do not fail) when no server is configured, give the environment variable a project-specific name, and wait on a state you control rather than `load`. |
| External provider with callbacks (e.g. payments) | a factory resolving one provider service per provider code, all behind a single interface; callback endpoint → verify use case → post-verification completion use case | Keep the shape for **any** provider: one interface, a factory keyed by an enum, provider SDK types confined to Infrastructure, and no business logic in the callback controller. The providers themselves are always project-specific. |
| MediatR version | pinned 12.4.1 (13+ is dual-licensed) | Re-check licensing before bumping. Any package upgrade is a decision with a reason in a `// NOTE:`. |
| Opt-in stubs (captcha/email) | double-gated: non-production environment **and** a config flag | Reuse the double gate whenever you stub an external dependency for tests. |
| Test data seeding for E2E | dedicated seeder + session helper under `Support/` | Reuse the idea; keep fixtures empty until a second test needs them. |
| Central Package Management | versions only in `Directory.Packages.props`; pin a transitive directly when it is vulnerable | Keep CPM on; document every direct-vs-transitive pin. |

**Rule of thumb:** copy the *shape* (one place for a concern, one gate, one interface), never the *values* (counts, ranges, names, periods). If a value came from this project's domain, it is not a convention.

---

## 5. MUST — repo-level documentation and safety rules

- Write an `AGENTS.md` at the root with: stack table, project graph, layer rules, CQRS/logging/validation conventions, docs placement, test-mirroring rule, and the safety rules below. Agents and contributors read it before changing anything.
- Safety rules to state explicitly: never delete the database, drop tables, or delete/reset migrations without an explicit request; never print, copy or commit secrets (write `[REDACTED]`); read the code before modifying it; no unrelated changes or unprompted "modernization"; when docs and code disagree, report it.
- `// NOTE:` comments for non-obvious decisions (pinned packages, removed packages, deliberate DI exceptions, obsolete APIs) — the repo documents *why* in place.
- A migration is a schema decision: inspect `Migrations/` and the model snapshot first, and check entity + configuration + snapshot together before touching a relationship.

---

## 6. Composition root checklist (`Program.cs`)

Order matters; this is the sequence to assemble (values from the reference project are examples, not requirements):

1. Bootstrap logger → `try { … } catch { Log.Fatal } finally { Log.CloseAndFlush() }`.
2. Configuration extras (e.g. a local `secrets.json` loaded only in non-production).
3. Host logging: console + async rolling file, compact JSON formatter.
4. Layer services in dependency order: Persistence → Application → Infrastructure.
5. Opt-in stubs for external services, double-gated (non-production **and** config flag).
6. Encoders/localization needed for the UI language (e.g. an `HtmlEncoder` with the full `UnicodeRanges` when UI text uses a non-Latin script).
7. Authentication + authorization — configured once, here.
8. Session/cache/TempData **if** the UI needs them; cookie policy for consent where required.
9. MVC + Razor Pages, with global antiforgery for cookie-based forms.
10. Rate-limit policies, request-size ceilings (server + Kestrel + `FormOptions`).
11. Post-`Build()` validation: fail fast outside dev on missing secrets; a non-throwing coverage check locally.
12. Middleware order: exception handling → HTTPS/HSTS → static files → cookie policy → session → routing → rate limiter → authentication → authorization → custom middleware → status-code pages.
13. Area routes before the generic `default` route.

---

## 7. Order of work when scaffolding

1. `dotnet new sln`, `global.json`, `Directory.Packages.props` (CPM on), secrets template.
2. Six projects in the folder layout of §1; wire ProjectReferences; add them to the sln under the solution folders.
3. Domain: base entity (+ audit interface if you chose auditing), first aggregate, enums, exceptions.
4. Application: contracts, first feature (command + handler in one file), service registration.
5. Persistence: context, per-entity configuration, repositories, unit of work, service registration, first migration.
6. Infrastructure: external services behind interfaces, configuration POCOs, service registration.
7. Presentation: composition root per §6, thin controllers over MediatR, views/endpoints.
8. SharedKernel: `Logging/` event files from day one (general + exception blocks at minimum) plus the ids guide.
9. Test: three csprojs with mirrored `<RootNamespace>`, then tests written together with each feature.
10. `AGENTS.md`, `Docs/Docs/` tree, docs stub csproj.

---

## 8. Do not copy these accidents

Real repos accumulate drift. These were found in the reference codebase and must **not** be reproduced — copy the rule, not the accident:

| Accident | Do this instead |
|---|---|
| Two spellings of the soft-delete flag (`IsDeleted` and `IsDelete`) | one flag name, one pattern, only where the domain needs it |
| Misspelled file names (`Exeptions.cs`) | spell it correctly in new repos |
| Duplicate DI registrations of the same interface | register once; let the container warn on duplicates |
| `Compile Remove` globs left pointing at folders that no longer exist | verify every remove still matches a real path |
| Empty stray folders in `Src/` projects | don't recreate them |
| Hard-coded test/entity counts in docs | quote `dotnet test` output, or no totals |
| Cross-doc references to section numbers that don't exist | cite section headers that exist |
| Machine-specific absolute paths pasted from another machine into docs, csproj, scripts or agent output | keep every path repo-relative; ask the user for the root when in doubt (§0.1) |
| An event-id block used but missing from the ids guide | register the block when you open it |

---

## 9. Commands cheat-sheet

Run everything from the repo root (`<Root>`); the paths below are repo-relative and need no absolute prefix.

```bash
dotnet restore <Solution>.sln
dotnet build <Solution>.sln
dotnet run --project Src/Presentation/<Short>.Mvc
dotnet ef migrations add <Name>   --project Src/Infrastructure/<Short>.Persistence --startup-project Src/Presentation/<Short>.Mvc
dotnet ef migrations list         --project Src/Infrastructure/<Short>.Persistence --startup-project Src/Presentation/<Short>.Mvc
dotnet ef database update         --project Src/Infrastructure/<Short>.Persistence --startup-project Src/Presentation/<Short>.Mvc
dotnet test Test/<Short>.UnitTests/<Short>.UnitTests.csproj
dotnet test Test/<Short>.IntegrationTests/<Short>.IntegrationTests.csproj
<PROJECT>_E2E_BASEURL=http://127.0.0.1:<port> dotnet test Test/<Short>.E2ETests/<Short>.E2ETests.csproj
powershell.exe -NoProfile -ExecutionPolicy Bypass -File Tools/check-test-mirror.ps1 -ReportOnly
pwsh bin/Debug/<tfm>/playwright.ps1 install
```

---

## 10. Definition of done for a change

- [ ] Business logic is in a handler; the entry point only translates HTTP ↔ command/query.
- [ ] DTOs, not entities, cross the boundary.
- [ ] New log statements use `[LoggerMessage]` with a registered event id.
- [ ] New/changed behaviour has tests in the correct suite, at the mirrored path, in the same change.
- [ ] No architecture shortcuts added (no new generic repository, no EF in Application, no gateway call in a controller).
- [ ] Chosen options (soft delete, auth, secrets, rate limits) are recorded in the project's `AGENTS.md` when you pick them.
- [ ] No machine-specific absolute path was introduced anywhere — code, docs, csproj, scripts, or chat output (§0.1).
- [ ] Docs/plans updated in `Docs/Docs/…`, conflicts reported rather than papered over.
