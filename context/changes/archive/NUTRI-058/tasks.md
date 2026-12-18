# NUTRI-058 tasks
- [ ] 1. Backend: migration (image_generations columns, ai_usages.image_generation_id, organizations.image_monthly_budget_usd), models, Images::{StartItem,StartBatch,RunGeneration,Approve,Discard,Quota}, ImageItemJob with retries, ai_usages recording, i18n, specs (incl. athlete API shows image_url after approve)
- [x] 2. UI (/admin): "Imagen con IA" panel in item screens (panel + staff), batch action in library lists, drafts review screen, i18n, request specs
- [ ] 3. Test audit (permission matrix, quota, retries, tenancy) and full gates
- [ ] 4. Docs: contract §11, schema, vision, service context, decision, user manual + screenshots
