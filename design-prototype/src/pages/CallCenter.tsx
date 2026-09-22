interface CallCenterProps {
  onCallFriend: (name: string) => void
}

const recent = [
  { name: 'Mia', duration: '8:42', time: '2h ago', img: 'https://images.unsplash.com/photo-1494790108377-be9c29b29330?w=96&h=96&fit=crop&auto=format' },
  { name: 'Jake', duration: '12:05', time: 'Yesterday', img: 'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?w=96&h=96&fit=crop&auto=format' },
  { name: 'Tom', duration: '5:30', time: 'Mon', img: 'https://images.unsplash.com/photo-1500648767791-00dcc994a43e?w=96&h=96&fit=crop&auto=format' },
  { name: 'Alex', duration: '18:22', time: 'Sun', img: 'https://images.unsplash.com/photo-1438761681033-6461ffad8d80?w=96&h=96&fit=crop&auto=format' },
]

export default function CallCenter({ onCallFriend }: CallCenterProps) {
  return (
    <div className="flex flex-col h-full bg-background overflow-y-auto no-scrollbar">
      <div className="px-5 pb-6">
        <h1 className="text-[28px] font-bold text-ink mt-2 mb-6">Calls</h1>

        {/* Big action buttons */}
        <div className="flex gap-4 mb-8">
          <button
            onClick={() => onCallFriend('Mia')}
            className="flex-1 flex flex-col items-center gap-2 py-5 rounded-[20px] active:scale-[0.97] transition-transform"
            style={{ background: '#FF7A45' }}
          >
            <div className="w-12 h-12 rounded-full bg-white/20 flex items-center justify-center">
              <svg width="26" height="26" viewBox="0 0 24 24" fill="white">
                <path d="M17 10.5V7c0-.55-.45-1-1-1H4c-.55 0-1 .45-1 1v10c0 .55.45 1 1 1h12c.55 0 1-.45 1-1v-3.5l4 4v-11l-4 4z"/>
              </svg>
            </div>
            <span className="text-white text-[15px] font-bold">Video call</span>
          </button>
          <button
            onClick={() => onCallFriend('Mia')}
            className="flex-1 flex flex-col items-center gap-2 py-5 rounded-[20px] active:scale-[0.97] transition-transform"
            style={{ background: '#7BA05B' }}
          >
            <div className="w-12 h-12 rounded-full bg-white/20 flex items-center justify-center">
              <svg width="26" height="26" viewBox="0 0 24 24" fill="white">
                <path d="M6.6 10.8c1.4 2.8 3.8 5.1 6.6 6.6l2.2-2.2c.3-.3.7-.4 1-.2 1.1.4 2.3.6 3.6.6.6 0 1 .4 1 1V20c0 .6-.4 1-1 1-9.4 0-17-7.6-17-17 0-.6.4-1 1-1h3.5c.6 0 1 .4 1 1 0 1.3.2 2.5.6 3.6.1.3 0 .7-.2 1L6.6 10.8z"/>
              </svg>
            </div>
            <span className="text-white text-[15px] font-bold">Voice call</span>
          </button>
        </div>

        {/* Recent */}
        <h2 className="text-[17px] font-bold text-ink mb-3">Recent</h2>
        <div className="flex flex-col gap-3">
          {recent.map((r) => (
            <div key={r.name} className="bg-surface rounded-[16px] shadow-card p-4 flex items-center gap-3">
              <img src={r.img} alt={r.name} className="w-12 h-12 rounded-full object-cover flex-shrink-0"/>
              <div className="flex-1 min-w-0">
                <p className="text-[15px] font-semibold text-ink">{r.name}</p>
                <p className="text-[12px] text-ink-secondary">{r.duration} · {r.time}</p>
              </div>
              <button
                onClick={() => onCallFriend(r.name)}
                className="w-9 h-9 rounded-full flex items-center justify-center flex-shrink-0 active:opacity-80"
                style={{ background: '#FFE3D4' }}
              >
                <svg width="16" height="16" viewBox="0 0 24 24" fill="#FF7A45">
                  <path d="M6.6 10.8c1.4 2.8 3.8 5.1 6.6 6.6l2.2-2.2c.3-.3.7-.4 1-.2 1.1.4 2.3.6 3.6.6.6 0 1 .4 1 1V20c0 .6-.4 1-1 1-9.4 0-17-7.6-17-17 0-.6.4-1 1-1h3.5c.6 0 1 .4 1 1 0 1.3.2 2.5.6 3.6.1.3 0 .7-.2 1L6.6 10.8z"/>
                </svg>
              </button>
            </div>
          ))}
        </div>
      </div>
    </div>
  )
}
