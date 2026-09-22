interface TodayProps {
  onQuestBoard: () => void
  onCallFriend: (name: string) => void
}

const friends = [
  { name: 'Mia', bond: 'Close Friend', bondColor: '#F5A623', status: 'online', img: 'https://images.unsplash.com/photo-1494790108377-be9c29b29330?w=96&h=96&fit=crop&auto=format' },
  { name: 'Jake', bond: 'Friend', bondColor: '#7BA05B', status: 'available', img: 'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?w=96&h=96&fit=crop&auto=format' },
  { name: 'Alex', bond: 'Acquaintance', bondColor: '#8A827A', status: 'offline', img: 'https://images.unsplash.com/photo-1438761681033-6461ffad8d80?w=96&h=96&fit=crop&auto=format' },
]

const statusDot = (status: string) =>
  status === 'online' ? 'bg-secondary' : status === 'available' ? 'bg-amber' : 'bg-ink-tertiary'

export default function Today({ onQuestBoard, onCallFriend }: TodayProps) {
  return (
    <div className="flex flex-col h-full bg-background overflow-y-auto no-scrollbar">
      <div className="px-5 pb-6">
        {/* Greeting row */}
        <div className="flex items-center justify-between mt-2 mb-5">
          <div>
            <p className="text-[13px] text-ink-secondary font-medium">Good morning</p>
            <h1 className="text-[22px] font-bold text-ink leading-tight">Sam 👋</h1>
          </div>
          <div className="flex items-center gap-2">
            {/* Streak flame */}
            <div
              className="flex items-center gap-1 px-2.5 py-1 rounded-full"
              style={{ background: 'linear-gradient(135deg, #FFB35C, #FF7A45)' }}
            >
              <svg width="14" height="16" viewBox="0 0 14 16" fill="white">
                <path d="M7 1C7 1 3.5 4.5 3.5 8.5C3.5 10.5 4.5 12 5.5 12.5C5 11 5.5 9.5 6.5 8.5C7 10 8 10.5 8 8.5C8 8.5 10 10 10 12C10 13.5 9 14.5 7 15C9.5 14.5 11.5 12.5 11.5 10C11.5 6 7 1 7 1Z" fill="white"/>
              </svg>
              <span className="text-white text-[13px] font-bold tabular">6</span>
            </div>
            {/* Level chip */}
            <div className="flex items-center gap-1 px-2.5 py-1 rounded-full bg-surface border border-stroke">
              <span className="text-[11px] font-semibold text-ink-secondary">Lv 12</span>
            </div>
          </div>
        </div>

        {/* Main quest card */}
        <button
          onClick={onQuestBoard}
          className="w-full bg-surface rounded-[20px] shadow-card p-5 flex items-start gap-4 mb-4 text-left active:scale-[0.98] transition-transform"
        >
          <div className="w-12 h-12 rounded-full flex-shrink-0 flex items-center justify-center" style={{ background: '#FFE3D4' }}>
            <svg width="24" height="24" viewBox="0 0 24 24" fill="#FF7A45">
              <path d="M20 2H4c-1.1 0-2 .9-2 2v18l4-4h14c1.1 0 2-.9 2-2V4c0-1.1-.9-2-2-2z"/>
            </svg>
          </div>
          <div className="flex-1 min-w-0">
            <div className="flex items-center gap-2 mb-0.5">
              <span className="text-[16px] font-bold text-ink">Daily Hello</span>
            </div>
            <p className="text-[13px] text-ink-secondary mb-2">5 min · Any friend</p>
            <div className="flex items-center gap-1">
              <span className="text-[12px] font-semibold" style={{ color: '#F5A623' }}>+10 Ember</span>
              <span className="text-[12px] text-ink-tertiary">·</span>
              <span className="text-[12px] font-semibold text-ink-secondary">+20 XP</span>
            </div>
          </div>
          <button
            onClick={(e) => { e.stopPropagation(); onCallFriend('Mia') }}
            className="flex-shrink-0 h-[36px] px-4 rounded-full text-[13px] font-semibold text-white active:opacity-90 transition-opacity"
            style={{ background: '#FF7A45' }}
          >
            Call now
          </button>
        </button>

        {/* Side quest row */}
        <div className="bg-surface rounded-[16px] shadow-card p-4 flex items-center gap-3 mb-6">
          <div className="w-10 h-10 rounded-full flex-shrink-0 flex items-center justify-center" style={{ background: '#E4F0D9' }}>
            <svg width="20" height="20" viewBox="0 0 24 24" fill="#7BA05B">
              <path d="M17 12h-5v5h5v-5zM16 1v2H8V1H6v2H5c-1.11 0-1.99.9-1.99 2L3 19c0 1.1.89 2 2 2h14c1.1 0 2-.9 2-2V5c0-1.1-.9-2-2-2h-1V1h-2zm3 18H5V8h14v11z"/>
            </svg>
          </div>
          <div className="flex-1 min-w-0">
            <p className="text-[14px] font-semibold text-ink">Weekly Reconnect</p>
            <p className="text-[12px] text-ink-secondary">10 min · friend 7+ days</p>
          </div>
          {/* Progress ring */}
          <svg width="36" height="36" viewBox="0 0 36 36">
            <circle cx="18" cy="18" r="14" fill="none" stroke="#E6E0D8" strokeWidth="3"/>
            <circle cx="18" cy="18" r="14" fill="none" stroke="#7BA05B" strokeWidth="3"
              strokeDasharray="87.96" strokeDashoffset="62" strokeLinecap="round" transform="rotate(-90 18 18)"/>
            <text x="18" y="22" textAnchor="middle" className="tabular" style={{ fontSize: 10, fontWeight: 700, fill: '#2B2622' }}>1/3</text>
          </svg>
        </div>

        {/* Friends to call */}
        <div className="mb-5">
          <div className="flex items-center justify-between mb-3">
            <h2 className="text-[17px] font-bold text-ink">Friends to call</h2>
            <button className="text-[14px] font-semibold" style={{ color: '#FF7A45' }}>See all</button>
          </div>
          <div className="flex flex-col gap-3">
            {friends.map((f) => (
              <div key={f.name} className="bg-surface rounded-[16px] shadow-card p-3.5 flex items-center gap-3">
                <div className="relative flex-shrink-0">
                  <img src={f.img} alt={f.name} className="w-12 h-12 rounded-full object-cover"/>
                  <div className={`absolute bottom-0 right-0 w-3 h-3 rounded-full border-2 border-white ${statusDot(f.status)}`}/>
                </div>
                <div className="flex-1 min-w-0">
                  <div className="flex items-center gap-2">
                    <span className="text-[15px] font-semibold text-ink">{f.name}</span>
                    <span
                      className="text-[11px] font-semibold px-2 py-0.5 rounded-full text-white"
                      style={{ background: f.bondColor }}
                    >{f.bond}</span>
                  </div>
                  <p className="text-[12px] text-ink-tertiary">
                    {f.status === 'online' ? 'Online now' : f.status === 'available' ? 'Available 7–9pm' : 'Last seen 2h ago'}
                  </p>
                </div>
                <button
                  onClick={() => onCallFriend(f.name)}
                  disabled={f.status === 'offline'}
                  className="w-9 h-9 rounded-full flex items-center justify-center flex-shrink-0 active:opacity-80 transition-opacity"
                  style={{ background: f.status === 'offline' ? '#E6E0D8' : '#FFE3D4' }}
                >
                  <svg width="18" height="18" viewBox="0 0 24 24" fill={f.status === 'offline' ? '#9A928A' : '#FF7A45'}>
                    <path d="M6.6 10.8c1.4 2.8 3.8 5.1 6.6 6.6l2.2-2.2c.3-.3.7-.4 1-.2 1.1.4 2.3.6 3.6.6.6 0 1 .4 1 1V20c0 .6-.4 1-1 1-9.4 0-17-7.6-17-17 0-.6.4-1 1-1h3.5c.6 0 1 .4 1 1 0 1.3.2 2.5.6 3.6.1.3 0 .7-.2 1L6.6 10.8z"/>
                  </svg>
                </button>
              </div>
            ))}
          </div>
        </div>

        {/* Progress card */}
        <button
          onClick={onQuestBoard}
          className="w-full bg-surface rounded-[16px] shadow-card p-4 text-left active:scale-[0.98] transition-transform"
        >
          <div className="flex items-center justify-between mb-3">
            <span className="text-[14px] font-bold text-ink">Weekly Progress</span>
            <span className="text-[13px] font-semibold text-ink-secondary">1 / 3</span>
          </div>
          <div className="w-full h-1.5 rounded-full bg-stroke mb-3">
            <div className="h-full rounded-full" style={{ width: '33%', background: '#FF7A45' }}/>
          </div>
          <div className="flex items-center justify-between">
            <span className="text-[12px] text-ink-secondary">Monthly: Bond Builder</span>
            <span className="text-[12px] font-semibold text-ink-secondary">32/60 min</span>
          </div>
          <div className="w-full h-1 rounded-full bg-stroke mt-2">
            <div className="h-full rounded-full" style={{ width: '53%', background: '#F5A623' }}/>
          </div>
        </button>
      </div>
    </div>
  )
}
