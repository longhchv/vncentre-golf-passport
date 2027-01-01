// Dựng supabase/functions/_shared/sg-plan.js từ src/features/sg/plan.ts để Edge Function và trang web dùng chung một bộ luật giao bài.
import { createHash } from 'node:crypto'
import { readFileSync, writeFileSync } from 'node:fs'
import { build } from 'rolldown' // đi kèm Vite

const SRC = ['src/features/sg/engine.ts', 'src/features/sg/plan.ts']
const sum = createHash('sha256').update(SRC.map((f) => readFileSync(f, 'utf8')).join('\n')).digest('hex').slice(0, 16)
const r = await build({ input: SRC[1], write: false, platform: 'neutral', output: { format: 'esm', comments: false } })
writeFileSync('supabase/functions/_shared/sg-plan.js', `// TỰ DỰNG bằng "npm run sg-plan", đừng sửa tay. nguồn: ${sum}\n${r.output[0].code}`)
console.log('sg-plan.js', sum)
