interface QuestBoardProps {
  onBack: () => void
  onCallNow: () => void
}

const weeklyQuests = [
  { name: 'Weekly Reconnect', sub: '10 min · friend 7+ days', reward: '+40 Ember', progress: 1, goal: 1, done: true },
  { name: 'Icebreaker', sub: '5 min · new friend', reward: '+30 Ember', progress: 0, goal: 1, done: false },
  { name: 'Weekend Adventure', sub: '20 min · close friend · weekend', reward: '+60 Ember', progress: 0, goal: 1, done: false },
]

export default function QuestBoard({ onBack, onCallNow }: QuestBoardProps) {
  return (
    <div className="flex flex-col h-full bg-background overflow-y-auto no-scrollbar">
      <div className="px-5 pb-8">
        {/* Header */}
        <div className="flex items-center gap-3 mt-2 mb-5">
          <button
            onClick={onBack}
            className="w-9 h-9 rounded-full flex items-center justify-center bg-surface shadow-card active:opacity-80"
          >
            <svg width="20" height="20" viewBox="0 0 24 24" fill="#2B2622">
              <path d="M20 11H7.83l5.59-5.59L12 4l-8 8 8 8 1.41-1.41L7.83 13H20v-2z"/>
            </svg>
          </button>
          <h1 className="text-[22px] font-bold text-ink">Quests</h1>
        </div>

        {/* Today section */}
        <h2 className="text-[13px] font-bold text-ink-secondary uppercase tracking-wider mb-3">Today</h2>

        {/* Main quest card */}
        <div className="bg-surface rounded-[20px] shadow-card p-5 mb-3">
          <div className="flex items-start gap-4">
            <div className="w-12 h-12 rounded-full flex-shrink-0 flex items-center justify-center" style={{ background: '#FFE3D4' }}>
              <svg width="24" height="24" viewBox="0 0 24 24" fill="#FF7A45">
                <path d="M20 2H4c-1.1 0-2 .9-2 2v18l4-4h14c1.1 0 2-.9 2-2V4c0-1.1-.9-2-2-2z"/>
              </svg>
            </div>
            <div className="flex-1">
              <p className="text-[16px] font-bold text-ink mb-0.5">Daily Hello</p>
              <p className="text-[13px] text-ink-secondary mb-2">5 min · Any friend</p>
              <div className="flex items-center gap-1">
                <span className="text-[12px] font-semibold" style={{ color: '#F5A623' }}>+10 Ember</span>
                <span className="text-[12px] text-ink-tertiary">·</span>
                <span className="text-[12px] font-semibold text-ink-secondary">+20 XP</span>
              </div>
            </div>
            <button
              onClick={onCallNow}
              className="flex-shrink-0 h-[36px] px-4 rounded-full text-[13px] font-semibold text-white"
              style={{ background: '#FF7A45' }}
            >
              Call now
            </button>
          </div>
        </div>

        {/* Side quest */}
        <div className="bg-surface rounded-[16px] shadow-card p-4 flex items-center gap-3 mb-6">
          <div className="w-10 h-10 rounded-full flex-shrink-0 flex items-center justify-center" style={{ background: '#E4F0D9' }}>
            <svg width="18" height="18" viewBox="0 0 24 24" fill="#7BA05B">
              <path d="M12 2C6.48 2 2 6.48 2 12s4.48 10 10 10 10-4.48 10-10S17.52 2 12 2zm-2 14.5v-9l6 4.5-6 4.5z"/>
            </svg>
          </div>
          <div className="flex-1">
            <p className="text-[14px] font-semibold text-ink">Daily Chat</p>
            <p className="text-[12px] text-ink-secondary">10 min · Any friend</p>
          </div>
          <svg width="36" height="36" viewBox="0 0 36 36">
            <circle cx="18" cy="18" r="14" fill="none" stroke="#E6E0D8" strokeWidth="3"/>
            <circle cx="18" cy="18" r="14" fill="none" stroke="#FF7A45" strokeWidth="3"
              strokeDasharray="87.96" strokeDashoffset="73" strokeLinecap="round" transform="rotate(-90 18 18)"/>
            <text x="18" y="22" textAnchor="middle" style={{ fontSize: 9, fontWeight: 700, fill: '#2B2622', fontFamily: 'inherit' }}>0/1</text>
          </svg>
        </div>

        {/* This week */}
        <h2 className="text-[13px] font-bold text-ink-secondary uppercase tracking-wider mb-3">This Week</h2>
        <div className="flex flex-col gap-3 mb-6">
          {weeklyQuests.map((q, i) => (
            <div key={q.name} className="bg-surface rounded-[16px] shadow-card p-4">
              <div className="flex items-center gap-3">
                <div
                  className="w-10 h-10 rounded-full flex-shrink-0 flex items-center justify-center"
                  style={{ background: q.done ? '#E4F0D9' : '#F5F2EE' }}
                >
                  {q.done ? (
                    <svg width="20" height="20" viewBox="0 0 24 24" fill="#7BA05B">
                      <path d="M9 16.17L4.83 12l-1.42 1.41L9 19 21 7l-1.41-1.41z"/>
                    </svg>
                  ) : (
                    <svg width="20" height="20" viewBox="0 0 24 24" fill="#9A928A">
                      <path d="M17 12h-5v5h5v-5zM16 1v2H8V1H6v2H5c-1.11 0-1.99.9-1.99 2L3 19c0 1.1.89 2 2 2h14c1.1 0 2-.9 2-2V5c0-1.1-.9-2-2-2h-1V1h-2zm3 18H5V8h14v11z"/>
                    </svg>
                  )}
                </div>
                <div className="flex-1 min-w-0">
                  <div className="flex items-center justify-between">
                    <p className={`text-[14px] font-semibold ${q.done ? 'text-ink-secondary line-through' : 'text-ink'}`}>{q.name}</p>
                    {i === 0 && (
                      <svg width="16" height="16" viewBox="0 0 24 24" fill="#9A928A" className="opacity-40">
                        <path d="M12 6v3l4-4-4-4v3c-4.42 0-8 3.58-8 8 0 1.57.46 3.03 1.24 4.26L6.7 14.8c-.45-.83-.7-1.79-.7-2.8 0-3.31 2.69-6 6-6zm6.76 1.74L17.3 9.2c.44.84.7 1.79.7 2.8 0 3.31-2.69 6-6 6v-3l-4 4 4 4v-3c4.42 0 8-3.58 8-8 0-1.57-.46-3.03-1.24-4.26z"/>
                      </svg>
                    )}
                  </div>
                  <p className="text-[12px] text-ink-tertiary">{q.sub}</p>
                  <div className="mt-2 w-full h-1 rounded-full bg-stroke">
                    <div className="h-full rounded-full transition-all" style={{
                      width: q.done ? '100%' : '0%',
                      background: q.done ? '#7BA05B' : '#FF7A45'
                    }}/>
                  </div>
                </div>
              </div>
            </div>
          ))}
        </div>

        {/* Monthly challenge */}
        <h2 className="text-[13px] font-bold text-ink-secondary uppercase tracking-wider mb-3">Monthly Challenge</h2>
        <div className="bg-surface rounded-[20px] shadow-card p-5">
          <div className="flex items-start gap-3 mb-4">
            <div className="w-12 h-12 rounded-full flex-shrink-0 flex items-center justify-center" style={{ background: '#FFE3D4' }}>
              <span className="text-[24px]">🤝</span>
            </div>
            <div className="flex-1">
              <p className="text-[16px] font-bold text-ink">Bond Builder</p>
              <p className="text-[13px] text-ink-secondary">60 min of calls this month</p>
            </div>
            <div className="text-right">
              <p className="text-[18px] font-bold text-ink tabular">32<span className="text-[13px] text-ink-tertiary">/60</span></p>
              <p className="text-[12px] text-ink-tertiary">min</p>
            </div>
          </div>
          <div className="w-full h-2 rounded-full bg-stroke mb-2">
            <div className="h-full rounded-full" style={{ width: '53%', background: 'linear-gradient(90deg, #FFB35C, #FF7A45)' }}/>
          </div>
          <div className="flex items-center justify-between">
            <span className="text-[12px] font-semibold" style={{ color: '#F5A623' }}>+120 Ember · +200 XP</span>
            <span className="text-[12px] text-ink-tertiary">12 days left</span>
          </div>
        </div>
      </div>
    </div>
  )
}
