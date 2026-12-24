import { useTranslation } from 'react-i18next'
import { cn } from '@/lib/utils'
import { setUnit, useUnit, type Unit } from './units'

/** Nút chọn yard (mặc định) hoặc mét cho mọi khoảng cách trong mục Tập luyện. */
export function UnitToggle({ className }: { className?: string }) {
  const { t } = useTranslation()
  const unit = useUnit()
  return (
    <div role="group" aria-label={t('training.unit.label')} className={cn('inline-flex shrink-0 rounded-full border border-navy/15 bg-white p-0.5 text-sm font-semibold', className)}>
      {(['yard', 'metre'] as Unit[]).map((u) => (
        <button key={u} type="button" aria-pressed={unit === u} onClick={() => setUnit(u)}
          className={cn('min-h-9 rounded-full px-3', unit === u ? 'bg-navy text-white' : 'text-navy/65')}>{t(`training.unit.${u}`)}</button>
      ))}
    </div>
  )
}
