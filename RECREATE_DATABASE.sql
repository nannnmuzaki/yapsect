-- ==================== COMPLETE DATABASE RESET ====================
-- ⚠️ WARNING: This will DELETE ALL DATA in your tables!
-- Only run this if you want to start fresh with the new schema

-- 1. DROP ALL TABLES (cascades will handle dependencies)
DROP TABLE IF EXISTS public.messages CASCADE;
DROP TABLE IF EXISTS public.room_participants CASCADE;
DROP TABLE IF EXISTS public.rooms CASCADE;
DROP TABLE IF EXISTS public.profiles CASCADE;

-- 2. CREATE TABLES WITH NEW SCHEMA

-- PROFILES
CREATE TABLE public.profiles (
  id uuid REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL PRIMARY KEY,
  username text,
  avatar_url text,
  created_at timestamp with time zone DEFAULT timezone('utc'::text, now())
);

-- ROOMS (now has created_by column)
CREATE TABLE public.rooms (
  id uuid DEFAULT gen_random_uuid() PRIMARY KEY,
  created_by uuid REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
  created_at timestamp with time zone DEFAULT timezone('utc'::text, now()) NOT NULL,
  name text NOT NULL
);

-- ROOM_PARTICIPANTS (now has is_owner column)
CREATE TABLE public.room_participants (
  room_id uuid REFERENCES public.rooms(id) ON DELETE CASCADE NOT NULL,
  user_id uuid REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
  room_key text NOT NULL,
  is_owner boolean DEFAULT false,
  joined_at timestamp with time zone DEFAULT timezone('utc'::text, now()),
  PRIMARY KEY (room_id, user_id)
);

-- MESSAGES
CREATE TABLE public.messages (
  id uuid DEFAULT gen_random_uuid() PRIMARY KEY,
  room_id uuid REFERENCES public.rooms(id) ON DELETE CASCADE NOT NULL,
  user_id uuid REFERENCES auth.users(id) ON DELETE CASCADE NOT NULL,
  content text NOT NULL,
  created_at timestamp with time zone DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- 3. ENABLE RLS
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.rooms ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.room_participants ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.messages ENABLE ROW LEVEL SECURITY;

-- 4. CREATE RLS POLICIES

-- Profiles: Public read, users manage own
CREATE POLICY "Public profiles" ON public.profiles 
  FOR SELECT 
  USING (true);

CREATE POLICY "Users insert own profile" ON public.profiles 
  FOR INSERT 
  WITH CHECK (auth.uid() = id);

CREATE POLICY "Users update own profile" ON public.profiles 
  FOR UPDATE 
  USING (auth.uid() = id);

-- Rooms: View if participant, create with self as creator
CREATE POLICY "See rooms if participant" ON public.rooms
  FOR SELECT
  USING (
    EXISTS (
      SELECT 1 FROM public.room_participants
      WHERE room_participants.room_id = rooms.id
      AND room_participants.user_id = auth.uid()
    )
  );

CREATE POLICY "Users can create rooms" ON public.rooms
  FOR INSERT
  WITH CHECK (auth.uid() = created_by);

CREATE POLICY "Room owners can delete" ON public.rooms
  FOR DELETE
  USING (
    EXISTS (
      SELECT 1 FROM public.room_participants
      WHERE room_participants.room_id = rooms.id
      AND room_participants.user_id = auth.uid()
      AND room_participants.is_owner = true
    )
  );

-- Room Participants: View all (no recursion), insert freely, delete self or owner can kick
CREATE POLICY "View participants" ON public.room_participants
  FOR SELECT
  TO authenticated
  USING (true);

CREATE POLICY "Add participants" ON public.room_participants
  FOR INSERT
  TO authenticated
  WITH CHECK (true);

CREATE POLICY "Leave or owner kicks" ON public.room_participants
  FOR DELETE
  TO authenticated
  USING (
    user_id = auth.uid()
    OR 
    EXISTS (
      SELECT 1 FROM public.room_participants rp
      WHERE rp.room_id = room_participants.room_id 
      AND rp.user_id = auth.uid()
      AND rp.is_owner = true
    )
  );

-- Messages: View/send only if participant, delete own
CREATE POLICY "See messages if participant" ON public.messages
  FOR SELECT
  USING (
    EXISTS (
      SELECT 1 FROM public.room_participants
      WHERE room_participants.room_id = messages.room_id
      AND room_participants.user_id = auth.uid()
    )
  );

CREATE POLICY "Insert messages if participant" ON public.messages
  FOR INSERT
  WITH CHECK (
    auth.uid() = user_id 
    AND EXISTS (
      SELECT 1 FROM public.room_participants
      WHERE room_participants.room_id = messages.room_id
      AND room_participants.user_id = auth.uid()
    )
  );

CREATE POLICY "Delete own messages" ON public.messages
  FOR DELETE
  USING (auth.uid() = user_id);

-- ✅ DONE! Database recreated with proper schema and policies
