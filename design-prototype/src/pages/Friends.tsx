import { useState } from 'react'

interface FriendsProps {
  onCallFriend: (name: string) => void
}

const allFriends = [
  { name: 'Tom', bond: 'Best Friend', bondColor: '#FF6B6B', status: 'online', img: 'https://images.unsplash.com/photo-1500648767791-00dcc994a43e?w=96&h=96&fit=crop&auto=format' },
  { name: 'Mia', bond: 'Close Friend', bondColor: '#F5A623', status: 'online', img: 'https://images.unsplash.com/photo-1494790108377-be9c29b29330?w=96&h=96&fit=crop&auto=format' },
  { name: 'Jake', bond: 'Friend', bondColor: '#7BA05B', status: 'available', img: 'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?w=96&h=96&fit=crop&auto=format' },
  { name: 'Alex', bond: 'Friend', bondColor: '#7BA05B', status: 'offline', img: 'https://images.unsplash.com/photo-1438761681033-6461ffad8d80?w=96&h=96&fit=crop&auto=format' },
  { name: 'Emma', bond: 'Acquaintance', bondColor: '#8A827A', status: 'offline', img: 'https://images.unsplash.com/photo-1544005313-94ddf0286df2?w=96&h=96&fit=crop&auto=format' },
]

type Filter = 'All' | 'Close' | 'Family'

const statusDot = (s: string) =>
  s === 'online' ? '#7BA05B' : s === 'available' ? '#F5A623' : '#9A928A'

export default function Friends({ onCallFriend }: FriendsProps) {
  const [filter, setFilter] = useState<Filter>('All')

  const filtered = allFriends.filter(f => {
    if (filter === 'Close') return f.bond === 'Best Friend' || f.bond === 'Close Friend'
    if (filter === 'Family') return false
    return true
  })

  return (
    <div className="flex flex-col h-full bg-background">
      {/* Header */}
      <div className="px-5 pt-2 pb-0 flex-shrink-0">
        <div className="flex items-center justify-between mt-1 mb-4">
          <h1 className="text-[28px] font-bold text-ink">Friends</h1>
          <button
            className="w-9 h-9 rounded-full flex items-center justify-center"
            style={{ background: '#FFE3D4' }}
          >
            <svg width="18" height="18" viewBox="0 0 24 24" fill="#FF7A45">
              <path d="M19 13h-6v6h-2v-6H5v-2h6V5h2v6h6v2z"/>
            </svg>
          </button>
        </div>

        {/* Segmented control */}
        <div className="flex bg-stroke rounded-[10px] p-0.5 mb-4">
          {(['All', 'Close', 'Family'] as Filter[]).map(f => (
            <button
              key={f}
              onClick={() => setFilter(f)}
              className="flex-1 py-1.5 rounded-[8px] text-[14px] font-semibold transition-all"
              style={{
                background: filter === f ? '#FF7A45' : 'transparent',
                color: filter === f ? 'white' : '#6B645E',
              }}
            >
              {f}
            </button>
          ))}
        </div>
      </div>

      {/* Friends list */}
      <div className="flex-1 overflow-y-auto no-scrollbar px-5 pb-4">
        {filtered.length === 0 ? (
          <div className="flex flex-col items-center justify-center pt-20 text-center">
            <div className="w-16 h-16 rounded-full bg-primary-soft flex items-center justify-center mb-4">
              <svg width="32" height="32" viewBox="0 0 24 24" fill="#FF7A45">
                <path d="M16 11c1.66 0 3-1.34 3-3s-1.34-3-3-3-3 1.34-3 3 1.34 3 3 3zm-8 0c1.66 0 3-1.34 3-3S9.66 5 8 5 5 6.34 5 8s1.34 3 3 3zm0 2c-2.33 0-7 1.17-7 3.5V19h14v-2.5C15 14.17 10.33 13 8 13z"/>
              </svg>
            </div>
            <p className="text-[16px] font-semibold text-ink mb-1">No friends here yet</p>
            <p className="text-[14px] text-ink-secondary">Invite someone you miss</p>
          </div>
        ) : (
          <div className="flex flex-col gap-3">
            {filtered.map((f) => (
              <div key={f.name} className="bg-surface rounded-[16px] shadow-card p-4 flex items-center gap-3">
                <div className="relative flex-shrink-0">
                  <img src={f.img} alt={f.name} className="w-12 h-12 rounded-full object-cover"/>
                  <div
                    className="absolute bottom-0 right-0 w-3 h-3 rounded-full border-2 border-white"
                    style={{ background: statusDot(f.status) }}
                  />
                </div>
                <div className="flex-1 min-w-0">
                  <div className="flex items-center gap-2 mb-0.5">
                    <span className="text-[15px] font-semibold text-ink">{f.name}</span>
                    <span
                      className="text-[11px] font-semibold px-2 py-0.5 rounded-full text-white"
                      style={{ background: f.bondColor }}
                    >{f.bond}</span>
                  </div>
                  <p className="text-[12px] text-ink-tertiary">
                    {f.status === 'online' ? 'Online now' : f.status === 'available' ? 'Available 7–9pm' : 'Last seen 3h ago'}
                  </p>
                </div>
                <button
                  onClick={() => onCallFriend(f.name)}
                  disabled={f.status === 'offline'}
                  className="w-10 h-10 rounded-full flex items-center justify-center flex-shrink-0 active:opacity-80 transition-opacity"
                  style={{ background: f.status !== 'offline' ? '#FF7A45' : '#E6E0D8' }}
                >
                  <svg width="18" height="18" viewBox="0 0 24 24" fill="white">
                    <path d="M17 10.5V7c0-.55-.45-1-1-1H4c-.55 0-1 .45-1 1v10c0 .55.45 1 1 1h12c.55 0 1-.45 1-1v-3.5l4 4v-11l-4 4z"/>
                  </svg>
                </button>
              </div>
            ))}
          </div>
        )}
      </div>
    </div>
  )
}
