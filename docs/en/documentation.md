# Documentation Policy

- Put human-readable project documentation under `docs/<locale>/`, such as
  `docs/zh-CN/` and `docs/en/`.
- Name locale directories with BCP 47 tags. Register new locales in
  `docs/README.md` and their local index.
- Keep equivalent multilingual documents aligned where practical.
- Put directory maps, module placement, build menus, and other changeable
  information in the relevant documents. Keep `AGENTS.md` focused on stable
  collaboration and engineering requirements.
- Record architecture, toolchain, and external dependency decisions in English
  in `DECISIONS.md`; do not use ADRs as a substitute for user or developer
  documentation.
