# NUTRI-055 tasks
- [ ] 1. Backend core: gem `anthropic`, migrations (ai_generations, ai_usages, organizations.ai_monthly_token_limit), models, `config/ai.yml`, `Ai::Client`/`AnthropicClient`/`FakeClient`, `Ai::Brief`, prompts, `Ai::RedLines`, validators, `Ai::StartGeneration`, `Ai::RunGeneration`, `AiGenerationJob`, `Ai::Quota`, `ai_usages`, `AiGenerationPolicy`, Notify `generation_done`, i18n, RSpec (acceptance: 5 gluten-free recipes)
- [ ] 2. Backoffice UI: panel `/admin/panel/ai` (form, usage meter, generations list with polling, results), «Generar con IA» in library tabs, «IA» badge; staff `/admin/ai_review` generate form + Publicar/Descartar; i18n; request specs
- [ ] 3. Test audit + full gates
- [ ] 4. Docs: contract §11 note, esquema-bd, vision, decision file, manual chapter + screenshots
