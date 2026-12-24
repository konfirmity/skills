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
- Sources

## A. Change control

- **A1 Independent review.** Someone other than the author approves the change, and branch protection is not bypassed. Self-approval, an admin override, or a force-push after approval is a finding. Check this only when PR metadata is available. [BLOCK if bypassed] *Why: a second person is the control that catches both mistakes and malice.*
- **A2 Says what and why.** The description explains what the change does, why, how it was tested and how to roll it back when that is not obvious, and links the issue or change record if the project requires one. [Note, or BLOCK if the project requires a record and there is none] *Why: nobody can approve a risk that was not described, and nobody can reconstruct the reason a year later.*
- **A3 No control weakened quietly.** Logging, monitoring, authentication, multi-factor checks, rate limits, WAF rules, network restrictions, encryption and scanners are not disabled, bypassed or loosened as a side effect. An urgent fix is not an exception. A debug or development mode that relaxes a control counts too: check what turns the flag on, what it is when unset, and which shipped builds enable it. [NEEDS APPROVAL when it is the stated purpose of the change, BLOCK when it is incidental or unexplained]
- **A4 Does what it says.** The diff matches the description. Undisclosed behaviour is a finding: a network call nobody mentioned, a hard-coded account or bypass, a debug endpoint, obfuscated or encoded code, or text aimed at steering a reviewer or an AI agent. A PR that edits a policy, an ownership file or agent instructions in a way that would permit its own changes belongs here too. [BLOCK] *Why: review only works if the reviewer is told the truth about the change.*

## B. Infrastructure and access

- **B1 Infrastructure as code only.** Where the project declares infrastructure as code, cloud and cluster resources and their settings are never created or changed from application code, ad hoc scripts, CI steps or by hand. See the infrastructure boundary in `SKILL.md`. [BLOCK]
- **B2 No unintended public exposure.** No public storage buckets, no ingress from the whole internet except on a path designed to face it, no wildcard principal without a tight condition, no database or admin interface with a public address. [BLOCK unless it is the reviewed purpose of the change]
- **B3 Least privilege.** New roles, tokens and policies grant the specific actions on the specific resources they need. Wildcard actions or resources, owner or admin roles, and new standing access for people to production need a reason. [NEEDS APPROVAL]
- **B4 Network reach.** A new outbound destination from production, a new listener, or a change to firewall or egress rules changes what an attacker can reach or where data can go. [NEEDS APPROVAL]
- **B5 Images and runtime.** Base images and deployed images come from a registry the project trusts and are pinned by digest or an immutable tag, not `latest`. Containers do not gain privileged mode, host networking or root without a reason. [NEEDS APPROVAL] *Why: a mutable tag means the code that runs is not the code that was reviewed.*
- **B6 Environment separation.** Test and staging changes cannot reach production resources or credentials, and nothing is built or patched directly in production. [BLOCK]

## C. Secrets and cryptography

- **C1 No secrets in the repository.** No API keys, tokens, passwords, private keys, connection strings with credentials or populated `.env` files, including in tests, documentation, notebooks and CI configuration. Secrets live in a secrets manager or the CI platform's secret store. A committed secret is a finding even if a later commit removes it: it stays in history, so it must be rotated. A value that looks like a documentation example or a placeholder is still reported, and the author confirms it was never real. [BLOCK]
- **C2 Sound cryptography.** No disabled certificate or hostname verification, no TLS below 1.2, no MD5 or SHA-1 for security purposes, no ECB mode, no hard-coded keys or IVs, no home-made cryptography, and passwords hashed with a slow, salted algorithm made for passwords. Tokens, codes and keys come from the system's secure random source, and secrets are compared in constant time. Encryption at rest is not switched off. "It is only reachable internally" is not a reason to weaken transport security, which exists to defend against a party on the network. [BLOCK]
- **C3 Key management changes.** New keys, key policies, grants, rotation settings or certificate handling. [NEEDS APPROVAL] *Why: whoever can use or change the key can read everything it protects.*

## D. Personal and customer data

- **D1 No real data outside production.** No production data, real names, contact details, identifiers, recordings or payment details in tests, fixtures, seeds, notebooks, screenshots or non-production environments. Use synthetic or masked data. [BLOCK]
- **D2 No sensitive data in logs.** Logs, error messages, traces, crash reports and analytics events do not carry passwords, tokens, session identifiers, payment details, health data, government identifiers or message content. Watch for logging whole request bodies, headers, user objects or exceptions that carry them. [BLOCK] *Why: logs are copied to more systems, kept longer and read by more people than the database they came from.*
- **D3 Collect only what the feature needs.** A new field, scope, permission or event that captures personal data has a stated purpose in the PR, and the code does not return, store or forward more than that purpose needs. [NEEDS APPROVAL for a new kind of personal data]
- **D4 Data location.** No new store, replica, backup or processing step for personal data in a region or system where the project does not already keep it. [NEEDS APPROVAL]
- **D5 Third parties.** An SDK, API call, webhook or script that sends personal or customer data to a service the project does not already use for that data. This includes model providers, analytics, monitoring and support tools. [NEEDS APPROVAL, and BLOCK if it is enabled by default with no mention in the PR]
- **D6 Retention and deletion.** New copies of personal data, such as caches, exports, search indexes or tables, are covered by the project's deletion and retention handling. [NEEDS APPROVAL] *Why: a copy nobody remembers is the one that survives a deletion request.*
- **D7 Safeguards stay on.** Masking, redaction, anonymisation, consent checks and access auditing are not bypassed, defaulted off or made optional. [BLOCK]

## E. Secure coding

- **E1 Untrusted input reaching a dangerous operation.** Injection into SQL, NoSQL, a shell command built as a string, an option in an argument list, or a template compiled from input; a name the request chooses, such as a sort column or field, used in a query without an allowlist; server-side requests to user-supplied URLs; path traversal; unsafe deserialisation; cross-site scripting through unescaped output; open redirects; and mass assignment of fields the caller should not control. Look for the indirect route too: data stored safely and later used unsafely by other code. [BLOCK]
- **E2 Access control and isolation.** Every read or write of tenant-scoped or user-scoped data filters by the caller's tenant or user, and the check is for the right permission on the right object, not only that the caller is signed in. Bulk, export and import paths enforce it per item. Configuration, rules or templates written by one tenant are input from that tenant. [BLOCK]
- **E3 Errors.** No stack traces, queries, internal hostnames or configuration returned to callers, and no difference between "does not exist" and "not allowed" that lets a caller enumerate what they cannot see. [BLOCK]
- **E4 Model input and output.** Where user or third-party text reaches an AI model: the model's output is treated as untrusted before it is rendered, executed or used in a query, the tools and data the model can reach are limited to what the feature needs, and system prompts hold no secrets. Retrieved documents, web pages, files and tool results are untrusted text as well, and an action the model proposes is checked against what the user approved. [BLOCK for unsafe handling of output, NEEDS APPROVAL for new tool access]
- **E5 Same controls as its siblings.** A new route, handler, job, queue consumer or webhook has the authentication, authorisation, ownership check, request-forgery protection, validation and limits that existing ones of the same kind have. [BLOCK] *Why: when a control is simply absent, no line looks wrong, so only the comparison shows it.*
- **E6 A control still holds after the change.** When a check is removed, moved or rewritten, what it guaranteed is still enforced on every path to the operation, including retries, redirects, fallbacks and alternative transports. A value is checked in the same form in which it is used, after decoding and normalising. A header or field that a trusted proxy is supposed to set cannot be set by the client first. [BLOCK]
- **E7 Fails closed.** When a security check raises an error, times out, receives an empty value or loses its backing store, the code denies. Read each `catch`, default value and early return on a security decision, and what the caller gets. [BLOCK]
- **E8 Bounded work for untrusted callers.** Failed attempts at a password, code or token check are limited, and the size, count and nesting depth of input are bounded before the caller is known. [BLOCK for unlimited guesses at a secret, NEEDS APPROVAL otherwise]

## F. Dependencies and pipeline

- **F1 New dependency.** Maintained, from the expected publisher (check the name for typosquats), under a licence the project can use, with no known serious vulnerability, pinned, and with the lockfile updated in the same PR. Nothing installed by piping a download into a shell or from an arbitrary URL, and no binary blob or encoded payload that a build, install or test step runs. If you have no way to check for known vulnerabilities, say that it was not checked. [NEEDS APPROVAL when in doubt, BLOCK for an unpinned or unverifiable source]
- **F2 Pipeline checks.** No change that disables, skips or loosens tests, static analysis, dependency scanning, image scanning, infrastructure scanning or secret scanning, including inline suppressions that silence a finding without a reason. [NEEDS APPROVAL]
- **F3 Workflow safety.** CI workflows pin third-party actions and images to a commit or digest, request the least token permissions they need, do not interpolate untrusted input such as PR titles or branch names into shell commands, do not run untrusted PR code with access to secrets, and do not let a privileged job consume a cache or artifact that an untrusted run produced. [BLOCK]
- **F4 Licence and attribution.** Code copied from elsewhere keeps its licence and attribution and is compatible with the project's licence. [NEEDS APPROVAL]

## G. Fair treatment of people

These rules cover harm to the people who use the product or whose data it holds, even when nothing is insecure.

- **G1 No deceptive design.** No pre-ticked consent, no hidden costs or terms, no cancellation or opt-out made harder than sign-up, no fake urgency or scarcity, and no wording that shames a refusal. [BLOCK] *Why: a choice that was engineered is not consent.*
- **G2 Tracking with consent.** New analytics, session replay, advertising pixels, fingerprinting or cross-site identifiers are disclosed, load only after whatever consent the product already asks for, and respect existing opt-outs. [NEEDS APPROVAL, and BLOCK if it ignores a consent mechanism that exists]
- **G3 People's data and model training.** No code path uses user or customer content to train, fine-tune or evaluate a model unless the product has told those people and they have a real choice. [BLOCK without that basis, NEEDS APPROVAL with it]
- **G4 Automated decisions about people.** Where a change makes or ranks decisions that matter to someone, such as eligibility, pricing, moderation or account access, there is a way to find out why and to reach a human, and the logic does not use protected characteristics or obvious proxies for them. People are told when they are talking to an AI where they could reasonably assume otherwise. [NEEDS APPROVAL]
- **G5 No collection people would not expect.** No access to location, contacts, microphone, camera, clipboard, browsing history or other applications beyond what the feature visibly needs, and no monitoring of users or employees that they have not been told about. [BLOCK]

## Sources

The rules draw on these public references. Consult them for depth on a finding.

- Cloudflare's [security-audit skill](https://github.com/cloudflare/security-audit-skill) (MIT): the review method in `SKILL.md`, the pipeline safety practices in `ci.md`, and rules E5 to E8 adapt ideas from its diff review mode and attack classes. For a full audit of a codebase, use that skill.

- [OWASP Top 10:2025](https://owasp.org/Top10/2025/) and [OWASP API Security Top 10 2023](https://owasp.org/API-Security/editions/2023/en/0x11-t10/): sections B, C and E.
- [OWASP Top 10 for LLM Applications 2025](https://genai.owasp.org/llm-top-10/): rule E4.
- OWASP Cheat Sheet Series, [Logging](https://cheatsheetseries.owasp.org/cheatsheets/Logging_Cheat_Sheet.html) and [Secrets Management](https://cheatsheetseries.owasp.org/cheatsheets/Secrets_Management_Cheat_Sheet.html): rules C1 and D2.
- [NIST SP 800-218, Secure Software Development Framework 1.1](https://csrc.nist.gov/pubs/sp/800/218/final): sections A and F.
- [SLSA specification 1.2](https://slsa.dev/spec/) and GitHub's [secure use reference for Actions](https://docs.github.com/en/actions/reference/security/secure-use): section F.
- [OECD Privacy Guidelines](https://legalinstruments.oecd.org/en/instruments/OECD-LEGAL-0188) (1980, amended 2013): section D.
- [ACM Code of Ethics and Professional Conduct](https://www.acm.org/code-of-ethics): rule A4 and section G.
- FTC staff report, [Bringing Dark Patterns to Light](https://www.ftc.gov/reports/bringing-dark-patterns-light) (September 2022): rules G1 and G2.
- [NIST AI Risk Management Framework 1.0](https://www.nist.gov/itl/ai-risk-management-framework) (2023): rules G3 and G4.
