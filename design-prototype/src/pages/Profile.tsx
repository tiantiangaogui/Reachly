const badges = ['🔥','👋','🌅','🌙','🤝','🌊']
const badgeColors = ['#FF7A45','#7BA05B','#F5A623','#A56BFF','#FF6B6B','#4DA6E0']

export default function Profile() {
  return (
    <div className="flex flex-col h-full bg-background overflow-y-auto no-scrollbar">
      <div className="px-5 pb-8">
        <h1 className="text-[28px] font-bold text-ink mt-2 mb-5">Profile</h1>

        {/* Profile card */}
        <div className="bg-surface rounded-[20px] shadow-card p-5 mb-4">
          <div className="flex items-center gap-4">
            <div className="relative flex-shrink-0">
              <img
                src="https://images.unsplash.com/photo-1535713875002-d1d0cf377fde?w=128&h=128&fit=crop&auto=format"
                className="w-[72px] h-[72px] rounded-full object-cover"
                alt="Sam"
              />
              {/* Level ring */}
              <svg className="absolute -inset-2" width="88" height="88" viewBox="0 0 88 88">
                <circle cx="44" cy="44" r="40" fill="none" stroke="#E6E0D8" strokeWidth="3"/>
                <circle cx="44" cy="44" r="40" fill="none" stroke="#C0C0C0" strokeWidth="3"
                  strokeDasharray="251.2" strokeDashoffset="55" strokeLinecap="round" transform="rotate(-90 44 44)"/>
              </svg>
            </div>
            <div className="flex-1">
              <h2 className="text-[22px] font-bold text-ink">Sam</h2>
              <div className="flex items-center gap-2 mt-1">
                <span className="text-[13px] font-semibold text-ink-secondary">Level 12</span>
                <span
                  className="text-[11px] font-semibold px-2 py-0.5 rounded-full text-white"
                  style={{ background: '#C0C0C0' }}
                >
                  Silver
                </span>
              </div>
              <div className="mt-2 w-full h-1.5 rounded-full bg-stroke">
                <div className="h-full rounded-full" style={{ width: '78%', background: '#C0C0C0' }}/>
              </div>
              <p className="text-[11px] text-ink-tertiary mt-1">780 / 1000 XP to Level 13</p>
            </div>
          </div>
        </div>

        {/* Ember balance */}
        <div className="bg-surface rounded-[20px] shadow-card p-5 mb-4">
          <div className="flex items-center gap-3">
            <div className="w-10 h-10 rounded-full flex items-center justify-center flex-shrink-0"
              style={{ background: 'linear-gradient(135deg, #FFB35C, #FF7A45)' }}>
              <svg width="20" height="20" viewBox="0 0 14 16" fill="white">
                <path d="M7 1C7 1 3.5 4.5 3.5 8.5C3.5 10.5 4.5 12 5.5 12.5C5 11 5.5 9.5 6.5 8.5C7 10 8 10.5 8 8.5C8 8.5 10 10 10 12C10 13.5 9 14.5 7 15C9.5 14.5 11.5 12.5 11.5 10C11.5 6 7 1 7 1Z"/>
              </svg>
            </div>
            <div className="flex-1">
              <p className="text-[13px] text-ink-secondary font-medium">Ember Balance</p>
              <p className="text-[22px] font-bold text-ink tabular">1,240</p>
            </div>
            <span className="text-[13px] font-semibold" style={{ color: '#FF7A45' }}>Ember</span>
          </div>
        </div>

        {/* Recent badges */}
        <div className="bg-surface rounded-[20px] shadow-card p-5 mb-4">
          <div className="flex items-center justify-between mb-4">
            <h3 className="text-[15px] font-bold text-ink">Recent Badges</h3>
            <span className="text-[13px] font-semibold" style={{ color: '#FF7A45' }}>12/22</span>
          </div>
          <div className="flex gap-3">
            {badges.map((b, i) => (
              <div
                key={i}
                className="w-[48px] h-[48px] rounded-full flex items-center justify-center flex-shrink-0"
                style={{ background: `${badgeColors[i]}22`, border: `1.5px solid ${badgeColors[i]}44` }}
              >
                <span className="text-[22px]">{b}</span>
              </div>
            ))}
          </div>
        </div>

        {/* Stats row */}
        <div className="grid grid-cols-3 gap-3 mb-4">
          {[
            { label: 'Total calls', value: '47' },
            { label: 'Streak', value: '6 days' },
            { label: 'Friends', value: '5' },
          ].map(s => (
            <div key={s.label} className="bg-surface rounded-[16px] shadow-card p-3 text-center">
              <p className="text-[20px] font-bold text-ink tabular">{s.value}</p>
              <p className="text-[11px] text-ink-tertiary">{s.label}</p>
            </div>
          ))}
        </div>

        {/* Settings rows */}
        <div className="bg-surface rounded-[20px] shadow-card overflow-hidden">
          {[
            { icon: '🔔', label: 'Notifications', hint: 'On' },
            { icon: '🌙', label: 'Do Not Disturb', hint: '11pm–7am' },
            { icon: '🔒', label: 'Privacy & Data', hint: '' },
            { icon: '⚙️', label: 'Settings', hint: '' },
          ].map((row, i, arr) => (
            <button
              key={row.label}
              className={`w-full flex items-center gap-3 px-4 py-3.5 text-left active:bg-stroke/30 transition-colors ${i < arr.length-1 ? 'border-b border-stroke' : ''}`}
            >
              <span className="text-[18px]">{row.icon}</span>
              <span className="flex-1 text-[15px] font-medium text-ink">{row.label}</span>
              {row.hint && <span className="text-[13px] text-ink-tertiary mr-1">{row.hint}</span>}
              <svg width="16" height="16" viewBox="0 0 24 24" fill="#9A928A">
                <path d="M10 6L8.59 7.41 13.17 12l-4.58 4.59L10 18l6-6z"/>
              </svg>
            </button>
          ))}
        </div>

        {/* Sign out */}
        <button className="w-full mt-4 h-[48px] rounded-[16px] text-[15px] font-semibold text-danger border border-danger/30 bg-surface shadow-card">
          Sign Out
        </button>
      </div>
    </div>
  )
}
