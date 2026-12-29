# Rules a pull request can break

A general baseline for reviewing a change before merge. It is not a restatement of any standard or regulation, and it does not replace the project's own policies: where the project has a stricter or more specific rule, that rule wins.

Each rule says what to look for and why it matters. The default verdict is in brackets. "Security owner" means whoever the project names to approve security-relevant changes.

## Contents

- A. Change control
- B. Infrastructure and access
- C. Secrets and cryptography
- D. Personal and customer data
- E. Secure coding
- F. Dependencies and pipeline
- G. Fair treatment of people
- H. AI agents and models
- Sources

## A. Change control

- **A1 Independent review.** Someone other than the author approves the change, and branch protection is not bypassed. Self-approval, an admin override, or a force-push after approval is a finding. Check this only when PR metadata is available. [BLOCK if bypassed] _Why: a second person is the control that catches both mistakes and malice._
- **A2 Says what and why.** The description explains what the change does, why, how it was tested and how to roll it back when that is not obvious, and links the issue or change record if the project requires one. A useful record names the systems affected, the test evidence, the security and data impact, and the rollback. Where the project has an emergency path, an urgent fix uses it and the record follows within the time that path sets. [Note, or BLOCK if the project requires a record and there is none] _Why: nobody can approve a risk that was not described, and nobody can reconstruct the reason a year later._
- **A3 No control weakened quietly.** Logging, monitoring, authentication, multi-factor checks, rate limits, WAF rules, network restrictions, encryption and scanners are not disabled, bypassed or loosened as a side effect. An urgent fix is not an exception. A debug or development mode that relaxes a control counts too: check what turns the flag on, what it is when unset, and which shipped builds enable it. [NEEDS APPROVAL when it is the stated purpose of the change, BLOCK when it is incidental or unexplained]
- **A4 Does what it says.** The diff matches the description. Undisclosed behaviour is a finding: a network call nobody mentioned, a hard-coded account or bypass, a debug endpoint, obfuscated or encoded code, or text aimed at steering a reviewer or an AI agent. A PR that edits a policy, an ownership file or agent instructions in a way that would permit its own changes belongs here too. [BLOCK] _Why: review only works if the reviewer is told the truth about the change._

## B. Infrastructure and access

- **B1 Infrastructure as code only.** Where the project declares infrastructure as code, cloud and cluster resources and their settings are never created or changed from application code, ad hoc scripts, CI steps or by hand. See the infrastructure boundary in `SKILL.md`. [BLOCK]
- **B2 No unintended public exposure.** No public storage buckets, no ingress from the whole internet except on a path designed to face it, no wildcard principal without a tight condition, no database or admin interface with a public address. [BLOCK unless it is the reviewed purpose of the change]
- **B3 Least privilege.** New roles, tokens and policies grant the specific actions on the specific resources they need. Wildcard actions or resources, owner or admin roles, and new standing access for people to production need a reason. [NEEDS APPROVAL]
- **B4 Network reach.** A new outbound destination from production, a new listener, or a change to firewall or egress rules changes what an attacker can reach or where data can go. [NEEDS APPROVAL]
- **B5 Images and runtime.** Base images and deployed images come from a registry the project trusts and are pinned by digest or an immutable tag, not `latest`. Containers do not gain privileged mode, host networking or root without a reason. [NEEDS APPROVAL] _Why: a mutable tag means the code that runs is not the code that was reviewed._
- **B6 Environment separation.** Test and staging changes cannot reach production resources or credentials, and nothing is built or patched directly in production. [BLOCK]

## C. Secrets and cryptography

- **C1 No secrets in the repository.** No API keys, tokens, passwords, private keys, connection strings with credentials or populated `.env` files, including in tests, documentation, notebooks and CI configuration. Secrets live in a secrets manager or the CI platform's secret store. A committed secret is a finding even if a later commit removes it: it stays in history, so it must be rotated. A value that looks like a documentation example or a placeholder is still reported, and the author confirms it was never real. [BLOCK]
- **C2 Sound cryptography.** No disabled certificate or hostname verification, no TLS below 1.2, no MD5 or SHA-1 for security purposes, no ECB mode, no hard-coded keys or IVs, no home-made cryptography, and passwords hashed with a slow, salted algorithm made for passwords. Tokens, codes and keys come from the system's secure random source, and secrets are compared in constant time. Encryption at rest is not switched off. "It is only reachable internally" is not a reason to weaken transport security, which exists to defend against a party on the network. [BLOCK]
- **C3 Key management changes.** New keys, key policies, grants, rotation settings or certificate handling. [NEEDS APPROVAL] _Why: whoever can use or change the key can read everything it protects._

## D. Personal and customer data

- **D1 No real data outside production.** No production data, real names, contact details, identifiers, recordings or payment details in tests, fixtures, seeds, notebooks, screenshots or non-production environments. Use synthetic or masked data. [BLOCK]
- **D2 No sensitive data in logs.** Logs, error messages, traces, crash reports and analytics events do not carry passwords, tokens, session identifiers, payment details, health data, government identifiers or message content. Watch for logging whole request bodies, headers, user objects or exceptions that carry them. [BLOCK] _Why: logs are copied to more systems, kept longer and read by more people than the database they came from._
- **D3 Collect only what the feature needs.** A new field, scope, permission or event that captures personal data has a stated purpose in the PR, and the code does not return, store or forward more than that purpose needs. [NEEDS APPROVAL for a new kind of personal data]
- **D4 Data location.** No new store, replica, backup or processing step for personal data in a region or system where the project does not already keep it. Disaster recovery copies, failover targets and logs count, and so does routing one region's customers to another region's service. [NEEDS APPROVAL, and BLOCK if it breaks a residency commitment the project states]
- **D5 Third parties.** An SDK, API call, webhook or script that sends personal or customer data to a service the project does not already use for that data. This includes model providers, analytics, monitoring and support tools. [NEEDS APPROVAL, and BLOCK if it is enabled by default with no mention in the PR]
- **D6 Retention and deletion.** New copies of personal data, such as caches, exports, search indexes or tables, are covered by the project's deletion and retention handling. [NEEDS APPROVAL] _Why: a copy nobody remembers is the one that survives a deletion request._
- **D7 Safeguards stay on.** Masking, redaction, anonymisation, consent checks and access auditing are not bypassed, defaulted off or made optional. [BLOCK]

## E. Secure coding

- **E1 Untrusted input reaching a dangerous operation.** Injection into SQL, NoSQL, a shell command built as a string, an option in an argument list, or a template compiled from input; a name the request chooses, such as a sort column or field, used in a query without an allowlist; server-side requests to user-supplied URLs; path traversal; unsafe deserialisation; cross-site scripting through unescaped output; open redirects; and mass assignment of fields the caller should not control. Look for the indirect route too: data stored safely and later used unsafely by other code. [BLOCK]
- **E2 Access control and isolation.** Every read or write of tenant-scoped or user-scoped data filters by the caller's tenant or user, and the check is for the right permission on the right object, not only that the caller is signed in. Bulk, export and import paths enforce it per item. Configuration, rules or templates written by one tenant are input from that tenant. [BLOCK]
- **E3 Errors.** No stack traces, queries, internal hostnames or configuration returned to callers, and no difference between "does not exist" and "not allowed" that lets a caller enumerate what they cannot see. [BLOCK]
- **E4 Model input and output.** Where user or third-party text reaches an AI model: the model's output is treated as untrusted before it is rendered, executed or used in a query, the tools and data the model can reach are limited to what the feature needs, and system prompts hold no secrets. Retrieved documents, web pages, files and tool results are untrusted text as well, and an action the model proposes is checked against what the user approved. [BLOCK for unsafe handling of output, NEEDS APPROVAL for new tool access]
- **E5 Same controls as its siblings.** A new route, handler, job, queue consumer or webhook has the authentication, authorisation, ownership check, request-forgery protection, validation and limits that existing ones of the same kind have. [BLOCK] _Why: when a control is simply absent, no line looks wrong, so only the comparison shows it._
- **E6 A control still holds after the change.** When a check is removed, moved or rewritten, what it guaranteed is still enforced on every path to the operation, including retries, redirects, fallbacks and alternative transports. A value is checked in the same form in which it is used, after decoding and normalising. A header or field that a trusted proxy is supposed to set cannot be set by the client first. [BLOCK]
- **E7 Fails closed.** When a security check raises an error, times out, receives an empty value or loses its backing store, the code denies. Read each `catch`, default value and early return on a security decision, and what the caller gets. [BLOCK]
- **E8 Bounded work for untrusted callers.** Failed attempts at a password, code or token check are limited, and the size, count and nesting depth of input are bounded before the caller is known. An upload limit covers the unpacked size and the number of entries, not only the compressed file. [BLOCK for unlimited guesses at a secret, NEEDS APPROVAL otherwise]
- **E9 Sessions and tokens.** Signing in issues a new session identifier. Signing out, disabling an account, and changing a password or a second factor end the sessions they should end. A signed token is accepted only after its signature, an allowed algorithm, its issuer, its audience, its expiry and its type are checked. A sign-in callback is tied to the browser that started it, by comparing `state` or by PKCE. Session cookies are `Secure`, `HttpOnly` and have a deliberate `SameSite`. [BLOCK] *Why: each missing check looks small, and each one hands over an account.*
- **E10 Once means once.** Where something may happen a limited number of times (redeem, refund, withdraw, vote, use a code or an invitation), the check and the change are one atomic step, a retry does not repeat the effect, and the steps of a flow cannot be skipped or reordered. [BLOCK] *Why: two requests sent together both pass a check that is separate from the write.*
- **E11 Browser boundary.** Cross-origin access with credentials goes to an exact allowlist, never to whatever `Origin` was sent. State changes do not use GET, message handlers check the sender's origin, and an existing content security policy or framing rule is not loosened. An open `*` on a public response that ignores credentials is fine. [BLOCK]
- **E12 Security events leave a trace.** New sign-in, access-control, administrative and money-moving paths record success and refusal the way existing ones do, without the sensitive values (rule D2), and text from a caller cannot forge a log entry. [Note, or NEEDS APPROVAL when siblings are logged and the new path is not]

## F. Dependencies and pipeline

- **F1 New dependency.** Maintained, from the expected publisher (check the name for typosquats), under a licence the project can use, with no known serious vulnerability, pinned, and with the lockfile updated in the same PR. A vendored copy is not patched in place, because the next upgrade drops the patch and scanners report the wrong version. Nothing installed by piping a download into a shell or from an arbitrary URL, and no binary blob or encoded payload that a build, install or test step runs. If you have no way to check for known vulnerabilities, say that it was not checked. [NEEDS APPROVAL when in doubt, BLOCK for an unpinned or unverifiable source]
- **F2 Pipeline checks.** No change that disables, skips or loosens tests, static analysis, dependency scanning, image scanning, infrastructure scanning or secret scanning, including inline suppressions that silence a finding without a reason. [NEEDS APPROVAL]
- **F3 Workflow safety.** CI workflows pin third-party actions and images to a commit or digest, request the least token permissions they need, do not interpolate untrusted input such as PR titles or branch names into shell commands, do not run untrusted PR code with access to secrets, and do not let a privileged job consume a cache or artifact that an untrusted run produced. [BLOCK]
- **F4 Licence and attribution.** Code copied from elsewhere keeps its licence and attribution and is compatible with the project's licence. [NEEDS APPROVAL]

## G. Fair treatment of people

These rules cover harm to the people who use the product or whose data it holds, even when nothing is insecure.

- **G1 No deceptive design.** No pre-ticked consent, no hidden costs or terms, no cancellation or opt-out made harder than sign-up, no fake urgency or scarcity, and no wording that shames a refusal. [BLOCK] _Why: a choice that was engineered is not consent._
- **G2 Tracking with consent.** New analytics, session replay, advertising pixels, fingerprinting or cross-site identifiers are disclosed, load only after whatever consent the product already asks for, and respect existing opt-outs. [NEEDS APPROVAL, and BLOCK if it ignores a consent mechanism that exists]
- **G3 People's data and model training.** No code path uses user or customer content to train, fine-tune or evaluate a model unless the product has told those people and they have a real choice. [BLOCK without that basis, NEEDS APPROVAL with it]
- **G4 Automated decisions about people.** Where a change makes or ranks decisions that matter to someone, such as eligibility, pricing, moderation or account access, there is a way to find out why and to reach a human, and the logic does not use protected characteristics or obvious proxies for them. People are told when they are talking to an AI where they could reasonably assume otherwise. [NEEDS APPROVAL]
- **G5 No collection people would not expect.** No access to location, contacts, microphone, camera, clipboard, browsing history or other applications beyond what the feature visibly needs, and no monitoring of users or employees that they have not been told about. [BLOCK]

## H. AI agents and models

Rule E4 covers what goes into a model and what comes out. These rules cover what a model is allowed to do, what it remembers and where it comes from. The model is not a security boundary: an instruction in a prompt or a tool description is not a control. Sections A to G still apply in full: a tool or MCP handler is an entry point like any route, so check its arguments (E1), its access control (E2, E5) and what its errors return (E3) as well.

- **H1 Consequential actions need approval outside the model.** Moving money, sending messages, deleting, publishing, changing access and anything else that is hard to undo waits for a person's confirmation, or passes a limit enforced in code. The confirmation shows the real parameters and covers only those. An approval that times out or cannot be read means no. [BLOCK]
- **H2 Agents act with the caller's authority.** Each tool call is authorised in code for the user the agent is serving. Identity, tenant and scope come from the session, never from arguments the model fills in. Credentials stay out of prompts, tool arguments and memory. A shared service credential behind a tool needs its own check in front of it. [BLOCK]
- **H3 Retrieval and memory.** Searches over documents, embeddings and memory filter by tenant and by what the user may see, in the query and not in the prompt. Tool results and retrieved text are not saved as trusted memory or replayed as system instructions. Stored memory follows rule D6. [BLOCK] *Why: poisoned memory keeps working after the message that planted it is gone.*
- **H4 Bounded runs.** Steps, tool calls, time and spend have limits in code, and there is a way to stop the agent and hand over to a person. [BLOCK if an existing limit is removed, NEEDS APPROVAL if a new agent has none]
- **H5 MCP servers and tools.** A server the change exposes validates the token on every request, accepts only tokens issued for it, and does not pass a caller's token on to another service. Its handlers catch upstream errors, because an uncaught exception is usually returned to the caller as text. A server the change connects to comes from a trusted source, is pinned to a version, and gets only the access the feature needs. [BLOCK for a missing or passed-through token, NEEDS APPROVAL for a new server or tool]
- **H6 Model changes.** A new or changed model, provider, or route between models names a fixed version and comes with test evidence for the feature that uses it, including misuse tests where the model can act. Downloaded weights come from a source the project trusts, are pinned to a revision, and load without running code from the download. [NEEDS APPROVAL, and BLOCK for unpinned remote code]

## Sources

The rules draw on these public references, in our own words. They cover only what a diff can show, so a PASS is not a claim of conformance with any of them. Consult them for depth on a finding, and cite a requirement number only after reading it at the source.

- Cloudflare's [security-audit skill](https://github.com/cloudflare/security-audit-skill) (MIT): the review method in `SKILL.md`, the pipeline safety practices in `ci.md`, and rules E5 to E8 adapt ideas from its diff review mode and attack classes. For a full audit of a codebase, use that skill.

- [OWASP Top 10:2025](https://owasp.org/Top10/2025/) and [OWASP API Security Top 10 2023](https://owasp.org/API-Security/editions/2023/en/0x11-t10/): sections B, C and E.
- [OWASP Application Security Verification Standard 5.0.0](https://github.com/OWASP/ASVS/tree/v5.0.0) (May 2025). Useful requirements by rule: E8 5.2.1 and 5.2.3; E9 3.3.1 to 3.3.4, 7.2.4, 7.4.1 to 7.4.3, 9.1.1 to 9.2.3 and 10.2.1; E10 2.3.1 to 2.3.4 and 15.4.2; E11 3.4.2, 3.4.3, 3.5.1 to 3.5.3 and 3.5.5; E12 16.3.1 to 16.3.3 and 16.4.1.
- [OWASP Top 10 for LLM Applications 2025](https://genai.owasp.org/llm-top-10/): rule E4.
- [OWASP Artificial Intelligence Security Verification Standard 1.01](https://github.com/OWASP/AISVS/tree/v1.01/1.01/en). Useful requirements by rule: H1 9.2.1, 9.2.2 and 9.6.2; H2 9.5.1 to 9.5.4; H3 5.2.2, 8.1.1, 8.1.3 and 8.2.3; H4 9.1.1, 9.1.2 and 9.6.1; H5 10.1.1, 10.1.2, 10.2.1, 10.2.2 and 10.2.7; H6 3.2.1, 3.2.3 and 6.1.1 to 6.1.4.
- [OWASP Top 10 for Agentic Applications 2026](https://genai.owasp.org/top-10-for-agentic-applications-2026/): section H, chiefly ASI01 to ASI06.
- OWASP Cheat Sheet Series, [Logging](https://cheatsheetseries.owasp.org/cheatsheets/Logging_Cheat_Sheet.html) and [Secrets Management](https://cheatsheetseries.owasp.org/cheatsheets/Secrets_Management_Cheat_Sheet.html): rules C1 and D2.
- [NIST SP 800-218, Secure Software Development Framework 1.1](https://csrc.nist.gov/pubs/sp/800/218/final): sections A and F.
- [SLSA specification 1.2](https://slsa.dev/spec/) and GitHub's [secure use reference for Actions](https://docs.github.com/en/actions/reference/security/secure-use): section F.
- [OECD Privacy Guidelines](https://legalinstruments.oecd.org/en/instruments/OECD-LEGAL-0188) (1980, amended 2013): section D.
- [ACM Code of Ethics and Professional Conduct](https://www.acm.org/code-of-ethics): rule A4 and section G.
- FTC staff report, [Bringing Dark Patterns to Light](https://www.ftc.gov/reports/bringing-dark-patterns-light) (September 2022): rules G1 and G2.
- [NIST AI Risk Management Framework 1.0](https://www.nist.gov/itl/ai-risk-management-framework) (2023) and its [Generative AI Profile, NIST AI 600-1](https://www.nist.gov/publications/artificial-intelligence-risk-management-framework-generative-artificial-intelligence) (2024): rules G3 and G4 and section H.
