import { useState } from 'react'

interface CallSetupProps {
  friend: string
  onBack: () => void
  onCall: () => void
}

const avatars: Record<string, string> = {
  Mia: 'https://images.unsplash.com/photo-1494790108377-be9c29b29330?w=128&h=128&fit=crop&auto=format',
  Jake: 'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?w=128&h=128&fit=crop&auto=format',
  Tom: 'https://images.unsplash.com/photo-1500648767791-00dcc994a43e?w=128&h=128&fit=crop&auto=format',
  Alex: 'https://images.unsplash.com/photo-1438761681033-6461ffad8d80?w=128&h=128&fit=crop&auto=format',
}

export default function CallSetup({ friend, onBack, onCall }: CallSetupProps) {
  const [mode, setMode] = useState<'video' | 'voice'>('video')
  const img = avatars[friend] || avatars['Mia']

  return (
    <div className="flex flex-col h-full bg-background">
      {/* Header */}
      <div className="px-5 flex items-center gap-3 mt-2 mb-6 flex-shrink-0">
        <button
          onClick={onBack}
          className="w-9 h-9 rounded-full flex items-center justify-center bg-surface shadow-card active:opacity-80"
        >
          <svg width="20" height="20" viewBox="0 0 24 24" fill="#2B2622">
            <path d="M20 11H7.83l5.59-5.59L12 4l-8 8 8 8 1.41-1.41L7.83 13H20v-2z"/>
          </svg>
        </button>
        <h1 className="text-[18px] font-bold text-ink">New Call</h1>
      </div>

      <div className="flex-1 flex flex-col items-center px-5">
        {/* Quest chip */}
        <div
          className="flex items-center gap-2 px-3 py-1.5 rounded-full mb-6"
          style={{ background: '#FFE3D4' }}
        >
          <svg width="14" height="14" viewBox="0 0 24 24" fill="#FF7A45">
            <path d="M20 2H4c-1.1 0-2 .9-2 2v18l4-4h14c1.1 0 2-.9 2-2V4c0-1.1-.9-2-2-2z"/>
          </svg>
          <span className="text-[13px] font-semibold" style={{ color: '#FF7A45' }}>Daily Hello · 5 min · +10 Ember</span>
        </div>

        {/* Avatar */}
        <img
          src={img}
          alt={friend}
          className="w-[88px] h-[88px] rounded-full object-cover mb-3 shadow-elevated"
        />
        <h2 className="text-[26px] font-bold text-ink mb-1">Call {friend}</h2>
        <p className="text-[14px] text-ink-secondary mb-8">Choose how you'd like to connect</p>

        {/* Media type cards */}
        <div className="flex gap-4 w-full mb-auto">
          {(['video', 'voice'] as const).map((m) => (
            <button
              key={m}
              onClick={() => setMode(m)}
              className="flex-1 flex flex-col items-center gap-3 py-5 rounded-[20px] transition-all active:scale-[0.97]"
              style={{
                background: mode === m ? '#FFE3D4' : '#FFFFFF',
                border: `2px solid ${mode === m ? '#FF7A45' : '#E6E0D8'}`,
                boxShadow: mode === m ? '0 8px 24px rgba(255,122,69,0.20)' : 'var(--shadow-card)',
              }}
            >
              <div
                className="w-12 h-12 rounded-full flex items-center justify-center"
                style={{ background: mode === m ? '#FF7A45' : '#F5F2EE' }}
              >
                {m === 'video' ? (
                  <svg width="24" height="24" viewBox="0 0 24 24" fill={mode === m ? 'white' : '#9A928A'}>
                    <path d="M17 10.5V7c0-.55-.45-1-1-1H4c-.55 0-1 .45-1 1v10c0 .55.45 1 1 1h12c.55 0 1-.45 1-1v-3.5l4 4v-11l-4 4z"/>
                  </svg>
                ) : (
                  <svg width="24" height="24" viewBox="0 0 24 24" fill={mode === m ? 'white' : '#9A928A'}>
                    <path d="M6.6 10.8c1.4 2.8 3.8 5.1 6.6 6.6l2.2-2.2c.3-.3.7-.4 1-.2 1.1.4 2.3.6 3.6.6.6 0 1 .4 1 1V20c0 .6-.4 1-1 1-9.4 0-17-7.6-17-17 0-.6.4-1 1-1h3.5c.6 0 1 .4 1 1 0 1.3.2 2.5.6 3.6.1.3 0 .7-.2 1L6.6 10.8z"/>
                  </svg>
                )}
              </div>
              <span
                className="text-[15px] font-bold capitalize"
                style={{ color: mode === m ? '#FF7A45' : '#2B2622' }}
              >
                {m === 'video' ? 'Video' : 'Voice'}
              </span>
              <span className="text-[12px] text-ink-tertiary">{m === 'video' ? 'Face to face' : 'Audio only'}</span>
            </button>
          ))}
        </div>

        {/* Reward hint */}
        <p className="text-[13px] text-ink-tertiary text-center mt-6 mb-4">
          Complete a 5-min call to earn <span className="font-semibold" style={{ color: '#F5A623' }}>+10 Ember</span> & <span className="font-semibold text-ink-secondary">+20 XP</span>
        </p>

        {/* Call button */}
        <button
          onClick={onCall}
          className="w-full h-[52px] rounded-full font-bold text-[17px] text-white shadow-elevated active:scale-[0.98] transition-transform mb-4"
          style={{ background: 'linear-gradient(135deg, #FF8A5C, #FF7A45)' }}
        >
          Call now
        </button>
      </div>
    </div>
  )
}
