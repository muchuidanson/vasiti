import React from 'react';
import { Home, ShoppingBag, Search, MessageCircle, User, Heart, Bell, Plus, Settings, ChevronLeft, Calendar, Filter, Menu, Share2, MoreHorizontal, Camera, Image, Video, MapPin, AtSign } from 'lucide-react';
import { ScreenName } from '../types';

interface BottomNavProps {
  currentScreen: ScreenName;
  onNavigate: (screen: ScreenName) => void;
  onCompose?: () => void;
}

export const BottomNav: React.FC<BottomNavProps> = ({ currentScreen, onNavigate, onCompose }) => {
  const getIconClass = (screen: ScreenName) => 
    `p-2 rounded-full transition-colors ${currentScreen === screen || (screen === ScreenName.SHOP && currentScreen === ScreenName.EVENT_DETAIL) ? 'text-orange-500' : 'text-gray-400 hover:text-gray-600'}`;

  // Helper to determine active state logic for generic tabs
  const isHome = currentScreen === ScreenName.HOME;
  const isDiscovery = currentScreen === ScreenName.DISCOVERY;
  const isShop = currentScreen === ScreenName.SHOP || currentScreen === ScreenName.EVENT_DETAIL;
  const isProfile = currentScreen === ScreenName.PROFILE;
  const isChat = currentScreen === ScreenName.CHAT_LIST || currentScreen === ScreenName.CHAT_DETAIL;

  return (
    <div className="fixed bottom-0 left-0 right-0 bg-white border-t border-gray-100 px-6 py-3 flex justify-between items-center z-50 pb-6">
      <button onClick={() => onNavigate(ScreenName.HOME)} className={isHome ? 'text-orange-500' : 'text-gray-400'}>
        <Home size={26} fill={isHome ? "currentColor" : "none"} />
      </button>
      
      {/* Dynamic Second Icon based on flow, sticking to Shop usually but Search in Discovery */}
      <button onClick={() => onNavigate(ScreenName.SHOP)} className={isShop ? 'text-orange-500' : 'text-gray-400'}>
        <ShoppingBag size={26} fill={isShop ? "currentColor" : "none"} />
      </button>

      {/* FAB or Middle Icon */}
      <button onClick={onCompose} className="bg-black text-white p-3 rounded-full -mt-8 shadow-lg shadow-black/30 transform transition active:scale-95">
        <Plus size={28} />
      </button>

      <button onClick={() => onNavigate(ScreenName.CHAT_LIST)} className={isChat ? 'text-orange-500' : 'text-gray-400'}>
        <MessageCircle size={26} fill={isChat ? "currentColor" : "none"} />
      </button>

      <button onClick={() => onNavigate(ScreenName.PROFILE)} className={isProfile ? 'text-orange-500' : 'text-gray-400'}>
        <User size={26} fill={isProfile ? "currentColor" : "none"} />
      </button>
    </div>
  );
};

export const Header: React.FC<{
  title?: string;
  leftIcon?: React.ReactNode;
  rightIcon?: React.ReactNode;
  onLeftClick?: () => void;
  onRightClick?: () => void;
  transparent?: boolean;
}> = ({ title, leftIcon, rightIcon, onLeftClick, onRightClick, transparent }) => (
  <div className={`fixed top-0 left-0 right-0 z-40 px-5 py-4 flex justify-between items-center ${transparent ? 'bg-transparent text-white' : 'bg-white text-gray-900'} transition-all`}>
    <button onClick={onLeftClick} className="p-1">
      {leftIcon}
    </button>
    {title && <h1 className={`text-xl font-bold tracking-tight uppercase ${!leftIcon && !rightIcon ? 'flex-1 text-center' : ''}`}>{title}</h1>}
    <button onClick={onRightClick} className="p-1 relative">
      {rightIcon}
    </button>
  </div>
);

export const SectionHeader: React.FC<{ title: string; action?: string; onAction?: () => void }> = ({ title, action, onAction }) => (
  <div className="flex justify-between items-end mb-4 px-5 mt-6">
    <h2 className="text-lg font-bold tracking-wide text-gray-900 uppercase">{title}</h2>
    {action && (
      <button onClick={onAction} className="text-sm text-orange-500 font-medium hover:text-orange-600">
        {action}
      </button>
    )}
  </div>
);

export const GradientButton: React.FC<{ children: React.ReactNode; onClick?: () => void; className?: string; fullWidth?: boolean }> = ({ children, onClick, className = '', fullWidth = true }) => (
  <button
    onClick={onClick}
    className={`${fullWidth ? 'w-full' : ''} bg-gradient-to-r from-orange-500 to-amber-400 text-white font-semibold py-4 rounded-full shadow-lg shadow-orange-500/30 active:scale-[0.98] transition-transform flex items-center justify-center gap-2 ${className}`}
  >
    {children}
  </button>
);
