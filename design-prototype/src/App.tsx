import { useState } from 'react'
import StatusBar from './components/StatusBar'
import TabBar from './components/TabBar'
import SignIn from './pages/SignIn'
import Today from './pages/Today'
import Friends from './pages/Friends'
import CallCenter from './pages/CallCenter'
import Achievements from './pages/Achievements'
import Profile from './pages/Profile'
import QuestBoard from './pages/QuestBoard'
import CallSetup from './pages/CallSetup'
import IncomingCall from './pages/IncomingCall'
import ActiveCall from './pages/ActiveCall'
import CallSummary from './pages/CallSummary'
import Reward from './pages/Reward'
import Unlock from './pages/Unlock'

type Screen =
  | 'signin'
  | 'today' | 'friends' | 'call-center' | 'achievements' | 'profile'
  | 'quest-board' | 'call-setup' | 'incoming-call' | 'active-call' | 'call-summary' | 'reward' | 'unlock'

type TabId = 'today' | 'friends' | 'call-center' | 'achievements' | 'profile'
const TAB_SCREENS: Screen[] = ['today', 'friends', 'call-center', 'achievements', 'profile']
const FULLSCREEN: Screen[] = ['incoming-call', 'active-call', 'reward', 'unlock']
const DARK_STATUS: Screen[] = ['incoming-call', 'reward', 'unlock']

export default function App() {
  const [screen, setScreen] = useState<Screen>('signin')
  const [activeTab, setActiveTab] = useState<TabId>('today')
  const [callFriend, setCallFriend] = useState('Mia')

  const isTab = TAB_SCREENS.includes(screen)
  const isFull = FULLSCREEN.includes(screen)
  const lightStatus = DARK_STATUS.includes(screen)

  const handleTabChange = (tab: TabId) => {
    setActiveTab(tab)
    setScreen(tab)
  }

  const handleCallFriend = (name: string) => {
    setCallFriend(name)
    setScreen('call-setup')
  }

  const renderScreen = () => {
    switch (screen) {
      case 'signin':
        return <SignIn onSignIn={() => { setScreen('today'); setActiveTab('today') }} />
      case 'today':
        return <Today onQuestBoard={() => setScreen('quest-board')} onCallFriend={handleCallFriend} />
      case 'friends':
        return <Friends onCallFriend={handleCallFriend} />
      case 'call-center':
        return <CallCenter onCallFriend={handleCallFriend} />
      case 'achievements':
        return <Achievements />
      case 'profile':
        return <Profile />
      case 'quest-board':
        return (
          <QuestBoard
            onBack={() => setScreen(activeTab)}
            onCallNow={() => setScreen('call-setup')}
          />
        )
      case 'call-setup':
        return (
          <CallSetup
            friend={callFriend}
            onBack={() => setScreen(activeTab)}
            onCall={() => setScreen('incoming-call')}
          />
        )
      case 'incoming-call':
        return (
          <IncomingCall
            friend={callFriend}
            onAccept={() => setScreen('active-call')}
            onDecline={() => setScreen('today')}
          />
        )
      case 'active-call':
        return <ActiveCall friend={callFriend} onEnd={() => setScreen('call-summary')} />
      case 'call-summary':
        return (
          <CallSummary
            friend={callFriend}
            onViewReward={() => setScreen('reward')}
            onDone={() => { setActiveTab('today'); setScreen('today') }}
          />
        )
      case 'reward':
        return <Reward onDone={() => { setActiveTab('today'); setScreen('today') }} onUnlock={() => setScreen('unlock')} />
      case 'unlock':
        return <Unlock onDone={() => { setActiveTab('today'); setScreen('today') }} />
      default:
        return null
    }
  }

  return (
    <div
      className="min-h-screen flex flex-col items-center justify-center"
      style={{ background: 'linear-gradient(145deg, #C8B9A8 0%, #BFB0A0 50%, #C4B5A4 100%)' }}
    >
      {/* Desktop label */}
      <div className="mb-4 hidden md:flex items-center gap-3">
        <div className="flex items-center gap-2 px-4 py-1.5 rounded-full bg-white/30 backdrop-blur-sm">
          <svg width="16" height="16" viewBox="0 0 40 48" fill="none">
            <defs><linearGradient id="lbl" x1="20" y1="48" x2="20" y2="0" gradientUnits="userSpaceOnUse"><stop offset="0%" stopColor="#F0453B"/><stop offset="100%" stopColor="#FFB35C"/></linearGradient></defs>
            <path d="M20 2C20 2 9 12 9 23C9 29.5 12 34 16 36C15 32 16.5 28.5 19 26C20 30 22 30.5 22 26C22 26 27 30 27 35C27 36.5 26.5 37.5 26 38.5C29 36.5 31 32 31 27C31 22 25 15 20 2Z" fill="url(#lbl)"/>
          </svg>
          <span className="text-[13px] font-semibold text-ink/70">Reachly · MVP Preview</span>
        </div>
      </div>

      {/* Phone frame */}
      <div
        className="relative flex flex-col overflow-hidden"
        style={{
          width: 393,
          height: 852,
          borderRadius: 44,
          background: '#F5F2EE',
          boxShadow: '0 32px 80px rgba(43,38,34,0.35), 0 0 0 1px rgba(0,0,0,0.08), inset 0 0 0 1px rgba(255,255,255,0.12)',
        }}
      >
        {/* Notch / Dynamic island */}
        <div className="absolute top-3 left-1/2 -translate-x-1/2 z-50">
          <div className="w-[120px] h-[34px] rounded-full bg-ink"/>
        </div>

        {/* Status bar */}
        {!isFull && <StatusBar light={lightStatus} />}

        {/* Page content */}
        <div className="flex-1 overflow-hidden relative" style={{ paddingTop: isFull ? 0 : 4 }}>
          {renderScreen()}
        </div>

        {/* Tab bar */}
        {isTab && (
          <TabBar activeTab={activeTab} onTabChange={handleTabChange} />
        )}
      </div>

      {/* Nav hint below phone */}
      {!isTab && screen !== 'signin' && (
        <div className="mt-4 hidden md:flex">
          <div className="px-4 py-1.5 rounded-full bg-white/25 backdrop-blur-sm">
            <span className="text-[12px] text-ink/60 font-medium">Navigate through the call flow above</span>
          </div>
        </div>
      )}
    </div>
  )
}
