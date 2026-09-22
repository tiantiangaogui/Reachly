type TabId = 'today' | 'friends' | 'call-center' | 'achievements' | 'profile'

interface TabBarProps {
  activeTab: TabId
  onTabChange: (tab: TabId) => void
}

const HomeIcon = ({ filled }: { filled: boolean }) => (
  <svg width="24" height="24" viewBox="0 0 24 24" fill="none">
    {filled ? (
      <path d="M10 20v-6h4v6h5v-8h3L12 3 2 12h3v8z" fill="currentColor"/>
    ) : (
      <path d="M10 20v-6h4v6h5v-8h3L12 3 2 12h3v8h5z" stroke="currentColor" strokeWidth="1.8" strokeLinejoin="round" fill="none"/>
    )}
  </svg>
)

const FriendsIcon = ({ filled }: { filled: boolean }) => (
  <svg width="24" height="24" viewBox="0 0 24 24" fill="none">
    {filled ? (
      <path d="M16 11c1.66 0 2.99-1.34 2.99-3S17.66 5 16 5c-1.66 0-3 1.34-3 3s1.34 3 3 3zm-8 0c1.66 0 2.99-1.34 2.99-3S9.66 5 8 5C6.34 5 5 6.34 5 8s1.34 3 3 3zm0 2c-2.33 0-7 1.17-7 3.5V19h14v-2.5c0-2.33-4.67-3.5-7-3.5zm8 0c-.29 0-.62.02-.97.05 1.16.84 1.97 1.97 1.97 3.45V19h6v-2.5c0-2.33-4.67-3.5-7-3.5z" fill="currentColor"/>
    ) : (
      <>
        <path d="M16 11c1.66 0 3-1.34 3-3s-1.34-3-3-3-3 1.34-3 3 1.34 3 3 3z" stroke="currentColor" strokeWidth="1.8" fill="none"/>
        <path d="M8 11c1.66 0 3-1.34 3-3S9.66 5 8 5 5 6.34 5 8s1.34 3 3 3z" stroke="currentColor" strokeWidth="1.8" fill="none"/>
        <path d="M8 13c-2.33 0-7 1.17-7 3.5V19h14v-2.5C15 14.17 10.33 13 8 13z" stroke="currentColor" strokeWidth="1.8" fill="none" strokeLinejoin="round"/>
        <path d="M16 13c-.29 0-.62.02-.97.05C16.19 13.89 17 15.02 17 16.5V19h6v-2.5C23 14.17 18.33 13 16 13z" stroke="currentColor" strokeWidth="1.8" fill="none" strokeLinejoin="round"/>
      </>
    )}
  </svg>
)

const VideoIcon = () => (
  <svg width="26" height="26" viewBox="0 0 24 24" fill="white">
    <path d="M17 10.5V7c0-.55-.45-1-1-1H4c-.55 0-1 .45-1 1v10c0 .55.45 1 1 1h12c.55 0 1-.45 1-1v-3.5l4 4v-11l-4 4z"/>
  </svg>
)

const TrophyIcon = ({ filled }: { filled: boolean }) => (
  <svg width="24" height="24" viewBox="0 0 24 24" fill="none">
    {filled ? (
      <path d="M19 5h-2V3H7v2H5c-1.1 0-2 .9-2 2v1c0 2.55 1.92 4.63 4.39 4.94.63 1.5 1.98 2.63 3.61 2.96V19H7v2h10v-2h-4v-3.1c1.63-.33 2.98-1.46 3.61-2.96C19.08 12.63 21 10.55 21 8V7c0-1.1-.9-2-2-2zM5 8V7h2v3.82C5.84 10.4 5 9.3 5 8zm14 0c0 1.3-.84 2.4-2 2.82V7h2v1z" fill="currentColor"/>
    ) : (
      <>
        <path d="M19 5h-2V3H7v2H5c-1.1 0-2 .9-2 2v1c0 2.55 1.92 4.63 4.39 4.94.63 1.5 1.98 2.63 3.61 2.96V19H7v2h10v-2h-4v-3.1c1.63-.33 2.98-1.46 3.61-2.96C19.08 12.63 21 10.55 21 8V7c0-1.1-.9-2-2-2zM5 8V7h2v3.82C5.84 10.4 5 9.3 5 8zm14 0c0 1.3-.84 2.4-2 2.82V7h2v1z" stroke="currentColor" strokeWidth="1.8" fill="none"/>
      </>
    )}
  </svg>
)

const PersonIcon = ({ filled }: { filled: boolean }) => (
  <svg width="24" height="24" viewBox="0 0 24 24" fill="none">
    {filled ? (
      <path d="M12 12c2.21 0 4-1.79 4-4s-1.79-4-4-4-4 1.79-4 4 1.79 4 4 4zm0 2c-2.67 0-8 1.34-8 4v2h16v-2c0-2.66-5.33-4-8-4z" fill="currentColor"/>
    ) : (
      <>
        <path d="M12 12c2.21 0 4-1.79 4-4s-1.79-4-4-4-4 1.79-4 4 1.79 4 4 4z" stroke="currentColor" strokeWidth="1.8" fill="none"/>
        <path d="M12 14c-2.67 0-8 1.34-8 4v2h16v-2c0-2.66-5.33-4-8-4z" stroke="currentColor" strokeWidth="1.8" fill="none" strokeLinejoin="round"/>
      </>
    )}
  </svg>
)

const tabs: { id: TabId; label: string }[] = [
  { id: 'today', label: 'Today' },
  { id: 'friends', label: 'Friends' },
  { id: 'call-center', label: '' },
  { id: 'achievements', label: 'Badges' },
  { id: 'profile', label: 'Profile' },
]

export default function TabBar({ activeTab, onTabChange }: TabBarProps) {
  return (
    <div className="relative flex-shrink-0 bg-surface border-t border-stroke">
      <div className="flex items-end h-[49px]">
        {tabs.map((tab) => {
          const isActive = activeTab === tab.id
          const isCenter = tab.id === 'call-center'

          if (isCenter) {
            return (
              <button
                key={tab.id}
                onClick={() => onTabChange(tab.id)}
                className="flex-1 flex justify-center items-end pb-1 relative"
              >
                <div
                  className="absolute bottom-2 w-[56px] h-[56px] rounded-full flex items-center justify-center shadow-elevated"
                  style={{ background: isActive ? '#E85A1F' : '#FF7A45' }}
                >
                  <VideoIcon />
                </div>
              </button>
            )
          }

          return (
            <button
              key={tab.id}
              onClick={() => onTabChange(tab.id)}
              className="flex-1 flex flex-col items-center justify-end pb-1.5 gap-0.5"
              style={{ color: isActive ? '#FF7A45' : '#9A928A' }}
            >
              {tab.id === 'today' && <HomeIcon filled={isActive} />}
              {tab.id === 'friends' && <FriendsIcon filled={isActive} />}
              {tab.id === 'achievements' && <TrophyIcon filled={isActive} />}
              {tab.id === 'profile' && <PersonIcon filled={isActive} />}
              <span className="text-[10px] font-medium">{tab.label}</span>
            </button>
          )
        })}
      </div>
      {/* Home indicator */}
      <div className="flex justify-center pb-1.5 pt-0.5">
        <div className="w-[120px] h-[4px] rounded-full bg-ink opacity-20"/>
      </div>
    </div>
  )
}
