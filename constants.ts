import { User, Post, Product, Event, ChatThread, Notification } from './types';

export const USERS: Record<string, User> = {
  current: {
    id: 'u1',
    name: 'Jordan Maxwell',
    avatar: 'https://picsum.photos/seed/jordan/200/200',
    university: 'Howard Univ.',
    verified: true,
    stats: { posts: 42, friends: '1.2k', following: 350 }
  },
  amara: { id: 'u2', name: 'Amara K.', avatar: 'https://picsum.photos/seed/amara/200/200' },
  marcus: { id: 'u3', name: 'Marcus T.', avatar: 'https://picsum.photos/seed/marcus/200/200' },
  jada: { id: 'u4', name: 'Jada Williams', avatar: 'https://picsum.photos/seed/jada/200/200' },
  trey: { id: 'u5', name: 'Trey Johnson', avatar: 'https://picsum.photos/seed/trey/200/200' },
  ebony: { id: 'u6', name: 'Ebony W.', avatar: 'https://picsum.photos/seed/ebony/200/200' },
};

export const POSTS: Post[] = [
  {
    id: 'p1',
    user: USERS.amara,
    image: 'https://picsum.photos/seed/study/800/800',
    caption: 'Study vibes @ the union #VasitiLife 📚✨',
    likes: 245,
    comments: 12,
    timeAgo: '2h ago',
  },
  {
    id: 'p2',
    user: USERS.marcus,
    image: 'https://picsum.photos/seed/art/800/800',
    caption: 'Weekend inspiration. The colors here are incredible 🎨🔥',
    likes: 892,
    comments: 45,
    timeAgo: '5h ago',
  }
];

export const PRODUCTS: Product[] = [
  {
    id: 'prod1',
    title: 'Calculus Vol. 2 (Used)',
    price: 45,
    image: 'https://picsum.photos/seed/book/400/400',
    seller: USERS.marcus,
    type: 'ITEM'
  },
  {
    id: 'prod2',
    title: 'Sony Noise Cancelling Headphones',
    price: 120,
    image: 'https://picsum.photos/seed/headphone/400/400',
    seller: USERS.jada,
    type: 'ITEM'
  },
  {
    id: 'serv1',
    title: 'Braiding & Hair Styling',
    price: 60,
    image: 'https://picsum.photos/seed/braids/400/400',
    seller: USERS.ebony,
    rating: 4.9,
    reviews: 24,
    type: 'SERVICE'
  },
  {
    id: 'serv2',
    title: 'Graphic Design Freelance',
    price: 30,
    image: 'https://picsum.photos/seed/graphic/400/400',
    seller: USERS.trey,
    rating: 5.0,
    reviews: 12,
    type: 'SERVICE'
  }
];

export const EVENTS: Event[] = [
  {
    id: 'e1',
    title: 'Afro-Tech Summit',
    date: 'Nov 12',
    time: '8:00 PM - 3:00 AM',
    location: 'Innovation Hub',
    image: 'https://picsum.photos/seed/tech/600/400',
    category: 'CAMPUS',
    attendees: [USERS.jada, USERS.trey],
  },
  {
    id: 'e2',
    title: 'Modern Art Showcase',
    date: 'Nov 18',
    location: 'Downtown Gallery',
    image: 'https://picsum.photos/seed/modernart/600/400',
    category: 'ART',
    attendees: [USERS.marcus, USERS.amara],
  },
  {
    id: 'e3',
    title: 'Afro-Future Festival 2024',
    date: 'Sat, Nov 12',
    time: '8:00 PM - 3:00 AM',
    location: 'Landmark Centre',
    image: 'https://picsum.photos/seed/festival/800/600',
    category: 'MUSIC FESTIVAL',
    price: 45.00,
    description: 'Experience the ultimate fusion of art, music, and technology at the Afro-Future Festival. We are bringing together the most vibrant minds and sounds from across the continent.',
    attendees: [USERS.jada, USERS.marcus, USERS.ebony]
  }
];

export const CHATS: ChatThread[] = [
  { id: 'c1', user: USERS.amara, lastMessage: 'Are we still on for the gallery visit later? 🎨', time: '12:42 PM', unreadCount: 2 },
  { id: 'c2', user: USERS.marcus, lastMessage: 'The new typography system looks insane! 🔥', time: 'Yesterday' },
  { id: 'c3', user: { name: 'Design Club', avatar: 'https://picsum.photos/seed/design/200/200', isGroup: true }, lastMessage: 'Jada: Meeting moved to room 304.', time: 'Yesterday' },
  { id: 'c4', user: USERS.trey, lastMessage: 'Did you get the notes from Chem 101?', time: 'Tue' },
];

export const NOTIFICATIONS: Notification[] = [
  { id: 'n1', type: 'LIKE', user: { id: 'u99', name: 'Sarah Jenkins', avatar: 'https://picsum.photos/seed/sarah/200/200' }, text: 'liked your photo from the Summer Art Gala.', time: '2m', read: false, image: 'https://picsum.photos/seed/gala/100/100' },
  { id: 'n2', type: 'EVENT', text: '"Modernist Typography Workshop" starts in 1 hour.', time: '1h', read: false },
  { id: 'n3', type: 'COMMENT', user: USERS.marcus, text: 'commented: "The spacing on this layout is incredible."', time: '2h', read: true, image: 'https://picsum.photos/seed/layout/100/100' },
];
