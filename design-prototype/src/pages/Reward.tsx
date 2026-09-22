interface RewardProps {
  onDone: () => void
  onUnlock: () => void
}

export default function Reward({ onDone, onUnlock }: RewardProps) {
  return (
    <div
      className="flex flex-col h-full items-center justify-between px-5 py-10"
      style={{ background: 'linear-gradient(160deg, #FFF5EE 0%, #FFE3D4 40%, #FFF0E8 100%)' }}
    >
      {/* Particles */}
      <div className="absolute inset-0 pointer-events-none overflow-hidden">
        {[...Array(12)].map((_, i) => (
          <div
            key={i}
            className="absolute rounded-full"
            style={{
              width: 8 + (i % 3) * 4,
              height: 8 + (i % 3) * 4,
              background: ['#FF7A45','#FFB35C','#F5A623','#FF6B6B'][i % 4],
              left: `${10 + (i * 17) % 80}%`,
              top: `${10 + (i * 23) % 70}%`,
              opacity: 0.4 + (i % 3) * 0.15,
              animation: `float-up ${1 + i * 0.1}s ease-out forwards`,
              animationDelay: `${i * 0.08}s`,
            }}
          />
        ))}
      </div>

      <div className="flex flex-col items-center flex-1 justify-center relative z-10">
        {/* Ember coin glow */}
        <div className="relative mb-6 animate-breathe">
          <div
            className="absolute inset-[-20px] rounded-full"
            style={{ background: 'radial-gradient(circle, rgba(255,179,92,0.4) 0%, transparent 70%)' }}
          />
          <div
            className="w-[100px] h-[100px] rounded-full flex items-center justify-center shadow-elevated"
            style={{ background: 'linear-gradient(135deg, #FFD36B, #FF7A45, #F0453B)' }}
          >
            <svg width="48" height="56" viewBox="0 0 40 48" fill="none">
              <path d="M20 2C20 2 9 12 9 23C9 29.5 12 34 16 36C15 32 16.5 28.5 19 26C20 30 22 30.5 22 26C22 26 27 30 27 35C27 36.5 26.5 37.5 26 38.5C29 36.5 31 32 31 27C31 22 25 15 20 2Z" fill="white" opacity="0.9"/>
              <path d="M20 30C18 30 16 32 16 35C16 37.5 17.5 39.5 20 40C22.5 39.5 24 37.5 24 35C24 32 22 30 20 30Z" fill="white" opacity="0.4"/>
            </svg>
          </div>
        </div>

        {/* Reward text */}
        <p className="text-[36px] font-bold text-ink mb-1 animate-float-up" style={{ animationDelay: '0.1s' }}>
          +10 Ember
        </p>
        <p className="text-[22px] font-semibold text-ink-secondary mb-8 animate-float-up" style={{ animationDelay: '0.2s' }}>
          +20 XP earned
        </p>

        {/* Streak bonus card */}
        <div
          className="w-full rounded-[20px] p-4 mb-4 animate-float-up"
          style={{ background: 'white', boxShadow: '0 8px 32px rgba(255,122,69,0.18)', animationDelay: '0.3s' }}
        >
          <div className="flex items-center gap-3">
            <div
              className="w-12 h-12 rounded-full flex items-center justify-center flex-shrink-0"
              style={{ background: 'linear-gradient(135deg, #FFB35C, #FF7A45)' }}
            >
              <span className="text-[22px]">🔥</span>
            </div>
            <div className="flex-1">
              <p className="text-[15px] font-bold text-ink">7-day streak!</p>
              <p className="text-[13px] text-ink-secondary">1.5× bonus applied</p>
            </div>
            <div className="text-right">
              <p className="text-[18px] font-bold" style={{ color: '#FF7A45' }}>×1.5</p>
            </div>
          </div>
          <div className="mt-3 pt-3 border-t border-stroke flex items-center justify-between">
            <span className="text-[14px] text-ink-secondary">Bonus Ember</span>
            <span className="text-[16px] font-bold" style={{ color: '#F5A623' }}>+5 Ember</span>
          </div>
        </div>

        {/* Total earned */}
        <div
          className="w-full rounded-[16px] p-3.5 flex items-center justify-between animate-float-up"
          style={{ background: '#FFE3D4', animationDelay: '0.4s' }}
        >
          <span className="text-[15px] font-bold" style={{ color: '#FF7A45' }}>Total earned today</span>
          <span className="text-[18px] font-bold text-ink">+15 Ember · +20 XP</span>
        </div>

        {/* Achievement tease */}
        <button
          onClick={onUnlock}
          className="mt-4 flex items-center gap-2 px-4 py-2 rounded-full bg-surface border border-stroke shadow-card animate-float-up"
          style={{ animationDelay: '0.5s' }}
        >
          <span className="text-[20px]">🏆</span>
          <span className="text-[13px] font-semibold text-ink">New badge unlocked! Tap to see</span>
          <svg width="14" height="14" viewBox="0 0 24 24" fill="#9A928A">
            <path d="M10 6L8.59 7.41 13.17 12l-4.58 4.59L10 18l6-6z"/>
          </svg>
        </button>
      </div>

      {/* CTA */}
      <button
        onClick={onDone}
        className="w-full h-[52px] rounded-full font-bold text-[17px] text-white shadow-elevated active:scale-[0.98] transition-transform relative z-10"
        style={{ background: 'linear-gradient(135deg, #FF8A5C, #FF7A45)' }}
      >
        Awesome! 🎉
      </button>
    </div>
  )
}
