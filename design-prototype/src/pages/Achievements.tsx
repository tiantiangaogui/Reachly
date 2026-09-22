import { useState } from 'react'

const badges = [
  { id: 1, name: '7-Day Flame', icon: '🔥', color: '#FF7A45', unlocked: true, cat: 'Streak' },
  { id: 2, name: 'First Hello', icon: '👋', color: '#7BA05B', unlocked: true, cat: 'Social' },
  { id: 3, name: 'Early Bird', icon: '🌅', color: '#F5A623', unlocked: true, cat: 'Moments' },
  { id: 4, name: 'Night Owl', icon: '🌙', color: '#A56BFF', unlocked: true, cat: 'Moments' },
  { id: 5, name: 'Bond Builder', icon: '🤝', color: '#FF6B6B', unlocked: true, cat: 'Bond' },
  { id: 6, name: 'Deep Dive', icon: '🌊', color: '#4DA6E0', unlocked: true, cat: 'Deep' },
  { id: 7, name: 'Marathon', icon: '⏱', color: '#7BA05B', unlocked: true, cat: 'Streak' },
  { id: 8, name: 'Social Butterfly', icon: '🦋', color: '#FF7A45', unlocked: true, cat: 'Social' },
  { id: 9, name: 'Family Time', icon: '🏠', color: '#F5A623', unlocked: true, cat: 'Bond' },
  { id: 10, name: 'Reconnect', icon: '🔗', color: '#7BA05B', unlocked: true, cat: 'Social' },
  { id: 11, name: 'Heart to Heart', icon: '💬', color: '#FF6B6B', unlocked: true, cat: 'Deep' },
  { id: 12, name: 'Weekend Vibes', icon: '✨', color: '#A56BFF', unlocked: true, cat: 'Moments' },
  { id: 13, name: '30-Day Blaze', icon: '🔥', color: '#E85A1F', unlocked: false, cat: 'Streak', progress: 6, goal: 30 },
  { id: 14, name: 'Milestone 50', icon: '🎯', color: '#4DA6E0', unlocked: false, cat: 'Social', progress: 23, goal: 50 },
  { id: 15, name: 'Soul Bond', icon: '💎', color: '#A56BFF', unlocked: false, cat: 'Bond', progress: 2, goal: 5 },
  { id: 16, name: 'Sunrise Club', icon: '🌄', color: '#F5A623', unlocked: false, cat: 'Moments', progress: 3, goal: 7 },
  { id: 17, name: 'Story Time', icon: '📖', color: '#7BA05B', unlocked: false, cat: 'Deep', progress: 4, goal: 10 },
  { id: 18, name: 'Team Spirit', icon: '🙌', color: '#FF7A45', unlocked: false, cat: 'Social', progress: 1, goal: 5 },
  { id: 19, name: 'Perfect Week', icon: '⭐', color: '#F5A623', unlocked: false, cat: 'Streak', progress: 5, goal: 7 },
  { id: 20, name: 'Night Chat', icon: '🌟', color: '#A56BFF', unlocked: false, cat: 'Moments', progress: 2, goal: 5 },
  { id: 21, name: 'Deep Roots', icon: '🌳', color: '#7BA05B', unlocked: false, cat: 'Bond', progress: 1, goal: 3 },
  { id: 22, name: '???', icon: '❓', color: '#9A928A', unlocked: false, hidden: true, cat: 'Moments' },
]

type Filter = 'All' | 'Streak' | 'Deep' | 'Bond' | 'Social' | 'Moments'

export default function Achievements() {
  const [filter, setFilter] = useState<Filter>('All')
  const filters: Filter[] = ['All', 'Streak', 'Deep', 'Bond', 'Social', 'Moments']

  const shown = filter === 'All' ? badges : badges.filter(b => b.cat === filter)
  const unlockedCount = badges.filter(b => b.unlocked).length

  return (
    <div className="flex flex-col h-full bg-background">
      <div className="px-5 flex-shrink-0">
        <h1 className="text-[28px] font-bold text-ink mt-2 mb-4">Achievements</h1>

        {/* Summary card */}
        <div className="bg-surface rounded-[16px] shadow-card p-4 mb-4">
          <div className="flex items-center justify-between mb-2">
            <span className="text-[14px] font-semibold text-ink">{unlockedCount}/{badges.length} unlocked</span>
            <span className="text-[13px] text-ink-secondary">{Math.round(unlockedCount/badges.length*100)}%</span>
          </div>
          <div className="w-full h-1.5 rounded-full bg-stroke">
            <div className="h-full rounded-full" style={{ width: `${unlockedCount/badges.length*100}%`, background: '#FF7A45' }}/>
          </div>
        </div>

        {/* Filter pills */}
        <div className="flex gap-2 overflow-x-auto no-scrollbar pb-1 mb-4">
          {filters.map(f => (
            <button
              key={f}
              onClick={() => setFilter(f)}
              className="flex-shrink-0 px-3.5 py-1.5 rounded-full text-[13px] font-semibold transition-all"
              style={{
                background: filter === f ? '#FF7A45' : '#FFFFFF',
                color: filter === f ? 'white' : '#6B645E',
                border: filter === f ? 'none' : '1px solid #E6E0D8',
              }}
            >
              {f}
            </button>
          ))}
        </div>
      </div>

      {/* Badge grid */}
      <div className="flex-1 overflow-y-auto no-scrollbar px-5 pb-6">
        <div className="grid grid-cols-3 gap-4">
          {shown.map((b) => (
            <div key={b.id} className="flex flex-col items-center gap-2">
              <div className="relative">
                {b.hidden ? (
                  <div className="w-[72px] h-[72px] rounded-full bg-stroke flex items-center justify-center">
                    <span className="text-[28px]">❓</span>
                  </div>
                ) : b.unlocked ? (
                  <div
                    className="w-[72px] h-[72px] rounded-full flex items-center justify-center shadow-card"
                    style={{ background: `${b.color}22`, border: `2px solid ${b.color}44` }}
                  >
                    <span className="text-[32px]">{b.icon}</span>
                  </div>
                ) : (
                  <div className="w-[72px] h-[72px] relative">
                    <div className="w-full h-full rounded-full bg-stroke/60 flex items-center justify-center">
                      <span className="text-[28px] grayscale opacity-40">{b.icon}</span>
                    </div>
                    {b.progress !== undefined && (
                      <svg className="absolute inset-0" width="72" height="72" viewBox="0 0 72 72">
                        <circle cx="36" cy="36" r="32" fill="none" stroke="#E6E0D8" strokeWidth="3"/>
                        <circle cx="36" cy="36" r="32" fill="none" stroke={b.color} strokeWidth="3"
                          strokeDasharray={`${2*Math.PI*32}`}
                          strokeDashoffset={`${2*Math.PI*32 * (1 - (b.progress||0)/(b.goal||1))}`}
                          strokeLinecap="round" transform="rotate(-90 36 36)"/>
                      </svg>
                    )}
                  </div>
                )}
              </div>
              <span className="text-[11px] font-medium text-ink-secondary text-center leading-tight">
                {b.hidden ? '???' : b.name}
              </span>
              {!b.unlocked && !b.hidden && b.progress !== undefined && (
                <span className="text-[10px] text-ink-tertiary">{b.progress}/{b.goal}</span>
              )}
            </div>
          ))}
        </div>
      </div>
    </div>
  )
}
