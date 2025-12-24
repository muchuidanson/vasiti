import React from 'react';
import { Heart, MessageCircle, Share2, Bookmark, MoreHorizontal } from 'lucide-react';
import { Post, User } from '../types';

export const StoryBubble: React.FC<{ user: User | {name: string, avatar: string, id: string}; isMe?: boolean }> = ({ user, isMe }) => (
  <div className="flex flex-col items-center mr-4 space-y-1">
    <div className={`relative p-[2px] rounded-full ${isMe ? 'border-2 border-dashed border-gray-300' : 'bg-gradient-to-tr from-orange-500 to-amber-300'}`}>
      <div className="bg-white p-[2px] rounded-full">
        <img src={user.avatar} alt={user.name} className="w-14 h-14 rounded-full object-cover" />
      </div>
      {isMe && <div className="absolute bottom-0 right-0 bg-orange-500 text-white rounded-full p-1"><span className="text-xs font-bold block w-2 h-2 leading-none">+</span></div>}
    </div>
    <span className="text-xs font-medium text-gray-700 truncate w-16 text-center">
      {isMe ? 'My Story' : user.name.split(' ')[0]}
    </span>
  </div>
);

export const PostCard: React.FC<{ post: Post }> = ({ post }) => (
  <div className="bg-white mb-6 pb-4 border-b border-gray-100 last:border-0">
    <div className="flex items-center justify-between px-5 mb-3">
      <div className="flex items-center space-x-3">
        <img src={post.user.avatar} alt={post.user.name} className="w-10 h-10 rounded-full object-cover" />
        <div>
          <h3 className="text-sm font-bold text-gray-900">{post.user.name}</h3>
          <p className="text-xs text-gray-500">{post.timeAgo} • Campus</p>
        </div>
      </div>
      <button><MoreHorizontal size={20} className="text-gray-400" /></button>
    </div>
    
    <div className="w-full aspect-square bg-gray-100 mb-3 relative overflow-hidden">
      <img src={post.image} alt="Post" className="w-full h-full object-cover" />
    </div>

    <div className="px-5">
      <div className="flex justify-between items-center mb-3">
        <div className="flex space-x-4">
          <button className="flex items-center space-x-1 text-gray-900">
            <Heart size={24} />
            <span className="text-sm font-semibold">{post.likes}</span>
          </button>
          <button className="flex items-center space-x-1 text-gray-900">
            <MessageCircle size={24} />
            <span className="text-sm font-semibold">{post.comments}</span>
          </button>
          <button className="text-gray-900"><Share2 size={24} /></button>
        </div>
        <button className="text-gray-900"><Bookmark size={24} /></button>
      </div>
      
      <p className="text-sm text-gray-800 leading-relaxed">
        <span className="font-semibold mr-2">{post.user.name}</span>
        {post.caption}
      </p>
    </div>
  </div>
);
