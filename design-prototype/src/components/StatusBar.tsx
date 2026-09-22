interface StatusBarProps {
  light?: boolean
}

export default function StatusBar({ light = false }: StatusBarProps) {
  const textColor = light ? 'text-white' : 'text-ink'
  return (
    <div className={`flex items-center justify-between px-6 pt-3.5 pb-1 flex-shrink-0 ${textColor}`}>
      <span className="text-[15px] font-semibold tabular">9:41</span>
      <div className="flex items-center gap-[5px]">
        {/* Signal */}
        <svg width="17" height="12" viewBox="0 0 17 12" fill="currentColor">
          <rect x="0" y="7" width="3" height="5" rx="0.8"/>
          <rect x="4.7" y="4.5" width="3" height="7.5" rx="0.8"/>
          <rect x="9.4" y="2" width="3" height="10" rx="0.8"/>
          <rect x="14.1" y="0" width="2.9" height="12" rx="0.8"/>
        </svg>
        {/* Wifi */}
        <svg width="16" height="11" viewBox="0 0 16 11" fill="currentColor">
          <circle cx="8" cy="10" r="1.4"/>
          <path d="M4.5 7.2C5.6 6.1 6.7 5.5 8 5.5s2.4.6 3.5 1.7l1.3-1.3C11.4 4.4 9.8 3.5 8 3.5S4.6 4.4 3.2 5.9l1.3 1.3z"/>
          <path d="M1.5 4.2C3.2 2.5 5.5 1.5 8 1.5s4.8 1 6.5 2.7l1.3-1.3C13.8.9 11.1 0 8 0S2.2.9.2 2.9l1.3 1.3z"/>
        </svg>
        {/* Battery */}
        <div className="flex items-center gap-px">
          <div className="relative w-[22px] h-[11px] rounded-[2.5px] border border-current opacity-35">
            <div className="absolute inset-[1.5px] rounded-[1.5px] bg-current opacity-100 w-[70%]"/>
          </div>
          <div className="w-[1.5px] h-[5px] rounded-full bg-current opacity-35"/>
        </div>
      </div>
    </div>
  )
}
