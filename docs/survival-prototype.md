# Survival prototype

Adds a pursuit encounter, health, stamina-based dodge, camera obstruction raycast and local progress persistence. The pursuer is explicitly a temporary label, not a finished Elsa model. The encounter is a gameplay adaptation, not a canonical reenactment.

## Manual acceptance tests
- Start a new save, speak to Emilia, visit the loot house, allow the pursuit to deplete health; verify return to spawn and retained memory.
- Speak to Emilia again, recruit Reinhard, return to the loot house, evade for at least eight seconds and maintain distance for two seconds; verify completion.
- Close and reopen; verify objective and memories persist.
- Move near walls and check camera obstruction, sprint and Alt dodge.

CI smoke test checks startup only; interactive acceptance and Vega 7 performance remain unverified. Character models and navigation-aware enemy movement remain outstanding.
