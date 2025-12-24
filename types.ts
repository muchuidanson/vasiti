export enum ScreenName {
  ONBOARDING = 'ONBOARDING',
  LOGIN = 'LOGIN',
  HOME = 'HOME',
  SHOP = 'SHOP',
  DISCOVERY = 'DISCOVERY',
  CHAT_LIST = 'CHAT_LIST',
  CHAT_DETAIL = 'CHAT_DETAIL',
  PROFILE = 'PROFILE',
  EVENT_DETAIL = 'EVENT_DETAIL',
  NOTIFICATIONS = 'NOTIFICATIONS',
  SETTINGS = 'SETTINGS',
  NEW_POST = 'NEW_POST'
}

export interface User {
  id: string;
  name: string;
  avatar: string;
  handle?: string;
  university?: string;
  verified?: boolean;
  stats?: {
    posts: number;
    friends: string;
    following: number;
  };
}

export interface Post {
  id: string;
  user: User;
  image?: string;
  caption: string;
  likes: number;
  comments: number;
  timeAgo: string;
  tags?: string[];
}

export interface Product {
  id: string;
  title: string;
  price: number;
  image: string;
  seller: User;
  description?: string;
  rating?: number;
  reviews?: number;
  type: 'ITEM' | 'SERVICE';
}

export interface Event {
  id: string;
  title: string;
  date: string;
  time?: string;
  location: string;
  image: string;
  price?: number;
  category: string;
  attendees: User[];
  description?: string;
}

export interface ChatThread {
  id: string;
  user: User | { name: string; avatar: string; isGroup?: boolean };
  lastMessage: string;
  time: string;
  unreadCount?: number;
  isOnline?: boolean;
}

export interface Notification {
  id: string;
  type: 'LIKE' | 'COMMENT' | 'FOLLOW' | 'EVENT' | 'SYSTEM';
  user?: User;
  text: string;
  time: string;
  read: boolean;
  image?: string; // For post preview
}
