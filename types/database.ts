export type Json =
  | string
  | number
  | boolean
  | null
  | { [key: string]: Json | undefined }
  | Json[]

export type Database = {
  // Allows to automatically instantiate createClient with right options
  // instead of createClient<Database, { PostgrestVersion: 'XX' }>(URL, KEY)
  __InternalSupabase: {
    PostgrestVersion: "14.17"
  }
  graphql_public: {
    Tables: {
      [_ in never]: never
    }
    Views: {
      [_ in never]: never
    }
    Functions: {
      graphql: {
        Args: {
          extensions?: Json
          operationName?: string
          query?: string
          variables?: Json
        }
        Returns: Json
      }
    }
    Enums: {
      [_ in never]: never
    }
    CompositeTypes: {
      [_ in never]: never
    }
  }
  public: {
    Tables: {
      admin_audit_events: {
        Row: {
          action: string
          actor_id: string | null
          created_at: string
          detail: NonNullable<Json>
          id: string
          target_id: string | null
          target_table: string
        }
        ComputedFields: never
        Insert: {
          action: string
          actor_id?: string | null
          created_at?: string
          detail?: NonNullable<Json>
          id?: string
          target_id?: string | null
          target_table: string
        }
        Update: {
          action?: string
          actor_id?: string | null
          created_at?: string
          detail?: NonNullable<Json>
          id?: string
          target_id?: string | null
          target_table?: string
        }
        Relationships: [
          {
            foreignKeyName: "admin_audit_events_actor_id_fkey"
            columns: ["actor_id"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
        ]
      }
      computer_inspections: {
        Row: {
          buyer_id: string
          created_at: string
          id: string
          laptop_for_sale_id: string
          notes: string | null
          purchase_id: string
          rejection_reason: string | null
          reviewed_at: string | null
          reviewed_by: string | null
          status: Database["public"]["Enums"]["inspection_status"]
          updated_at: string
          vendor_earnings_xaf: number
          vendor_id: string
        }
        ComputedFields: never
        Insert: {
          buyer_id: string
          created_at?: string
          id?: string
          laptop_for_sale_id: string
          notes?: string | null
          purchase_id: string
          rejection_reason?: string | null
          reviewed_at?: string | null
          reviewed_by?: string | null
          status?: Database["public"]["Enums"]["inspection_status"]
          updated_at?: string
          vendor_earnings_xaf: number
          vendor_id: string
        }
        Update: {
          buyer_id?: string
          created_at?: string
          id?: string
          laptop_for_sale_id?: string
          notes?: string | null
          purchase_id?: string
          rejection_reason?: string | null
          reviewed_at?: string | null
          reviewed_by?: string | null
          status?: Database["public"]["Enums"]["inspection_status"]
          updated_at?: string
          vendor_earnings_xaf?: number
          vendor_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "computer_inspections_buyer_id_fkey"
            columns: ["buyer_id"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "computer_inspections_laptop_for_sale_id_fkey"
            columns: ["laptop_for_sale_id"]
            isOneToOne: false
            referencedRelation: "laptops_for_sale"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "computer_inspections_purchase_id_fkey"
            columns: ["purchase_id"]
            isOneToOne: true
            referencedRelation: "user_bought_laptops"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "computer_inspections_reviewed_by_fkey"
            columns: ["reviewed_by"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "computer_inspections_vendor_id_fkey"
            columns: ["vendor_id"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
        ]
      }
      kyc: {
        Row: {
          back_id_image: string | null
          created_at: string
          front_facing_image: string | null
          front_id_image: string | null
          id: string
          reviewed_at: string | null
          reviewed_by: string | null
          status: Database["public"]["Enums"]["kyc_status"]
          updated_at: string
          user_id: string
        }
        ComputedFields: never
        Insert: {
          back_id_image?: string | null
          created_at?: string
          front_facing_image?: string | null
          front_id_image?: string | null
          id?: string
          reviewed_at?: string | null
          reviewed_by?: string | null
          status?: Database["public"]["Enums"]["kyc_status"]
          updated_at?: string
          user_id: string
        }
        Update: {
          back_id_image?: string | null
          created_at?: string
          front_facing_image?: string | null
          front_id_image?: string | null
          id?: string
          reviewed_at?: string | null
          reviewed_by?: string | null
          status?: Database["public"]["Enums"]["kyc_status"]
          updated_at?: string
          user_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "kyc_reviewed_by_fkey"
            columns: ["reviewed_by"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "kyc_user_id_fkey"
            columns: ["user_id"]
            isOneToOne: true
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
        ]
      }
      laptops_for_rent: {
        Row: {
          any_known_issues: string | null
          brand: string | null
          comes_with_charger: boolean
          condition: Database["public"]["Enums"]["laptop_condition"]
          created_at: string
          currency: string
          description: string | null
          id: string
          image_four: string | null
          image_one: string | null
          image_three: string | null
          image_two: string | null
          is_available: boolean
          keyboard_type: string | null
          location: string | null
          model: string | null
          name: string | null
          operating_system: string | null
          processor: string | null
          ram: string | null
          storage: string | null
          storage_type: Database["public"]["Enums"]["storage_drive_type"] | null
          updated_at: string
          user_id: string
          weekly_rate: number
        }
        ComputedFields: never
        Insert: {
          any_known_issues?: string | null
          brand?: string | null
          comes_with_charger?: boolean
          condition?: Database["public"]["Enums"]["laptop_condition"]
          created_at?: string
          currency?: string
          description?: string | null
          id?: string
          image_four?: string | null
          image_one?: string | null
          image_three?: string | null
          image_two?: string | null
          is_available?: boolean
          keyboard_type?: string | null
          location?: string | null
          model?: string | null
          name?: string | null
          operating_system?: string | null
          processor?: string | null
          ram?: string | null
          storage?: string | null
          storage_type?:
            | Database["public"]["Enums"]["storage_drive_type"]
            | null
          updated_at?: string
          user_id: string
          weekly_rate?: number
        }
        Update: {
          any_known_issues?: string | null
          brand?: string | null
          comes_with_charger?: boolean
          condition?: Database["public"]["Enums"]["laptop_condition"]
          created_at?: string
          currency?: string
          description?: string | null
          id?: string
          image_four?: string | null
          image_one?: string | null
          image_three?: string | null
          image_two?: string | null
          is_available?: boolean
          keyboard_type?: string | null
          location?: string | null
          model?: string | null
          name?: string | null
          operating_system?: string | null
          processor?: string | null
          ram?: string | null
          storage?: string | null
          storage_type?:
            | Database["public"]["Enums"]["storage_drive_type"]
            | null
          updated_at?: string
          user_id?: string
          weekly_rate?: number
        }
        Relationships: [
          {
            foreignKeyName: "laptops_for_rent_user_id_fkey"
            columns: ["user_id"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
        ]
      }
      laptops_for_sale: {
        Row: {
          brand: string | null
          condition: Database["public"]["Enums"]["laptop_condition"]
          condition_grade: string
          created_at: string
          currency: string
          description: string | null
          graphics_card: string | null
          id: string
          image_four: string | null
          image_one: string | null
          image_three: string | null
          image_two: string | null
          is_available: boolean
          like_count: number
          lowest_amount: number | null
          model: string | null
          model_3d_url: string | null
          name: string | null
          negotiable: boolean
          operating_system: string | null
          price: number
          processor: string | null
          processor_speed: string | null
          quarter: string | null
          ram: string | null
          share_count: number
          shipping_available: boolean
          shipping_cost: number | null
          shop_id: string | null
          storage: string | null
          storage_type: Database["public"]["Enums"]["storage_drive_type"] | null
          town: string | null
          updated_at: string
          user_id: string
          view_count: number
        }
        ComputedFields: never
        Insert: {
          brand?: string | null
          condition?: Database["public"]["Enums"]["laptop_condition"]
          condition_grade?: string
          created_at?: string
          currency?: string
          description?: string | null
          graphics_card?: string | null
          id?: string
          image_four?: string | null
          image_one?: string | null
          image_three?: string | null
          image_two?: string | null
          is_available?: boolean
          like_count?: number
          lowest_amount?: number | null
          model?: string | null
          model_3d_url?: string | null
          name?: string | null
          negotiable?: boolean
          operating_system?: string | null
          price: number
          processor?: string | null
          processor_speed?: string | null
          quarter?: string | null
          ram?: string | null
          share_count?: number
          shipping_available?: boolean
          shipping_cost?: number | null
          shop_id?: string | null
          storage?: string | null
          storage_type?:
            | Database["public"]["Enums"]["storage_drive_type"]
            | null
          town?: string | null
          updated_at?: string
          user_id: string
          view_count?: number
        }
        Update: {
          brand?: string | null
          condition?: Database["public"]["Enums"]["laptop_condition"]
          condition_grade?: string
          created_at?: string
          currency?: string
          description?: string | null
          graphics_card?: string | null
          id?: string
          image_four?: string | null
          image_one?: string | null
          image_three?: string | null
          image_two?: string | null
          is_available?: boolean
          like_count?: number
          lowest_amount?: number | null
          model?: string | null
          model_3d_url?: string | null
          name?: string | null
          negotiable?: boolean
          operating_system?: string | null
          price?: number
          processor?: string | null
          processor_speed?: string | null
          quarter?: string | null
          ram?: string | null
          share_count?: number
          shipping_available?: boolean
          shipping_cost?: number | null
          shop_id?: string | null
          storage?: string | null
          storage_type?:
            | Database["public"]["Enums"]["storage_drive_type"]
            | null
          town?: string | null
          updated_at?: string
          user_id?: string
          view_count?: number
        }
        Relationships: [
          {
            foreignKeyName: "laptops_for_sale_shop_id_fkey"
            columns: ["shop_id"]
            isOneToOne: false
            referencedRelation: "shops"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "laptops_for_sale_user_id_fkey"
            columns: ["user_id"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
        ]
      }
      payment_webhook_events: {
        Row: {
          created_at: string
          error_message: string | null
          fapshi_trans_id: string
          id: string
          idempotency_key: string | null
          payload: NonNullable<Json>
          payment_id: string | null
          processed_at: string | null
          processing_status: string
          status: string
          trans_type: string | null
          withdrawal_id: string | null
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          error_message?: string | null
          fapshi_trans_id: string
          id?: string
          idempotency_key?: never
          payload: NonNullable<Json>
          payment_id?: string | null
          processed_at?: string | null
          processing_status?: string
          status: string
          trans_type?: string | null
          withdrawal_id?: string | null
        }
        Update: {
          created_at?: string
          error_message?: string | null
          fapshi_trans_id?: string
          id?: string
          idempotency_key?: never
          payload?: NonNullable<Json>
          payment_id?: string | null
          processed_at?: string | null
          processing_status?: string
          status?: string
          trans_type?: string | null
          withdrawal_id?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "payment_webhook_events_payment_id_fkey"
            columns: ["payment_id"]
            isOneToOne: false
            referencedRelation: "payments"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "payment_webhook_events_withdrawal_id_fkey"
            columns: ["withdrawal_id"]
            isOneToOne: false
            referencedRelation: "withdrawals"
            referencedColumns: ["id"]
          },
        ]
      }
      payments: {
        Row: {
          amount_xaf: number
          buyer_id: string
          confirmed_at: string | null
          created_at: string
          currency: string
          external_id: string
          fapshi_financial_trans_id: string | null
          fapshi_medium: string | null
          fapshi_revenue_xaf: number | null
          fapshi_trans_id: string | null
          id: string
          initiated_at: string
          payment_link: string | null
          payment_method: Database["public"]["Enums"]["payment_method"] | null
          purchase_id: string
          raw_status_payload: Json | null
          status: Database["public"]["Enums"]["payment_status"]
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          amount_xaf: number
          buyer_id: string
          confirmed_at?: string | null
          created_at?: string
          currency?: string
          external_id: string
          fapshi_financial_trans_id?: string | null
          fapshi_medium?: string | null
          fapshi_revenue_xaf?: number | null
          fapshi_trans_id?: string | null
          id?: string
          initiated_at?: string
          payment_link?: string | null
          payment_method?: Database["public"]["Enums"]["payment_method"] | null
          purchase_id: string
          raw_status_payload?: Json | null
          status?: Database["public"]["Enums"]["payment_status"]
          updated_at?: string
        }
        Update: {
          amount_xaf?: number
          buyer_id?: string
          confirmed_at?: string | null
          created_at?: string
          currency?: string
          external_id?: string
          fapshi_financial_trans_id?: string | null
          fapshi_medium?: string | null
          fapshi_revenue_xaf?: number | null
          fapshi_trans_id?: string | null
          id?: string
          initiated_at?: string
          payment_link?: string | null
          payment_method?: Database["public"]["Enums"]["payment_method"] | null
          purchase_id?: string
          raw_status_payload?: Json | null
          status?: Database["public"]["Enums"]["payment_status"]
          updated_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "payments_buyer_id_fkey"
            columns: ["buyer_id"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "payments_purchase_id_fkey"
            columns: ["purchase_id"]
            isOneToOne: false
            referencedRelation: "user_bought_laptops"
            referencedColumns: ["id"]
          },
        ]
      }
      platform_commission_wallet: {
        Row: {
          balance_xaf: number
          id: number
          total_earned_xaf: number
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          balance_xaf?: number
          id?: number
          total_earned_xaf?: number
          updated_at?: string
        }
        Update: {
          balance_xaf?: number
          id?: number
          total_earned_xaf?: number
          updated_at?: string
        }
        Relationships: []
      }
      platform_settings: {
        Row: {
          commission_percent: number
          gateway_fee_percent: number
          id: number
          max_withdrawal_xaf: number
          min_withdrawal_xaf: number
          payout_balance_warning_xaf: number
          updated_at: string
          updated_by: string | null
        }
        ComputedFields: never
        Insert: {
          commission_percent?: number
          gateway_fee_percent?: number
          id?: number
          max_withdrawal_xaf?: number
          min_withdrawal_xaf?: number
          payout_balance_warning_xaf?: number
          updated_at?: string
          updated_by?: string | null
        }
        Update: {
          commission_percent?: number
          gateway_fee_percent?: number
          id?: number
          max_withdrawal_xaf?: number
          min_withdrawal_xaf?: number
          payout_balance_warning_xaf?: number
          updated_at?: string
          updated_by?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "platform_settings_updated_by_fkey"
            columns: ["updated_by"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
        ]
      }
      rental_verifications: {
        Row: {
          created_at: string
          id: string
          laptop_id: string
          owner_address: string
          owner_face_path: string
          owner_full_name: string
          owner_id_back_path: string | null
          owner_id_clear_path: string
          owner_id_number: string
          owner_id_path: string
          owner_location: string
          owner_phone: string
          reviewed_at: string | null
          reviewed_by: string | null
          status: Database["public"]["Enums"]["rental_review_status"]
          trustee_address: string
          trustee_face_path: string
          trustee_full_name: string
          trustee_id_back_path: string | null
          trustee_id_clear_path: string
          trustee_id_number: string
          trustee_id_path: string
          trustee_location: string
          trustee_phone: string
          updated_at: string
          user_id: string
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          id?: string
          laptop_id: string
          owner_address: string
          owner_face_path: string
          owner_full_name: string
          owner_id_back_path?: string | null
          owner_id_clear_path: string
          owner_id_number: string
          owner_id_path: string
          owner_location: string
          owner_phone: string
          reviewed_at?: string | null
          reviewed_by?: string | null
          status?: Database["public"]["Enums"]["rental_review_status"]
          trustee_address: string
          trustee_face_path: string
          trustee_full_name: string
          trustee_id_back_path?: string | null
          trustee_id_clear_path: string
          trustee_id_number: string
          trustee_id_path: string
          trustee_location: string
          trustee_phone: string
          updated_at?: string
          user_id: string
        }
        Update: {
          created_at?: string
          id?: string
          laptop_id?: string
          owner_address?: string
          owner_face_path?: string
          owner_full_name?: string
          owner_id_back_path?: string | null
          owner_id_clear_path?: string
          owner_id_number?: string
          owner_id_path?: string
          owner_location?: string
          owner_phone?: string
          reviewed_at?: string | null
          reviewed_by?: string | null
          status?: Database["public"]["Enums"]["rental_review_status"]
          trustee_address?: string
          trustee_face_path?: string
          trustee_full_name?: string
          trustee_id_back_path?: string | null
          trustee_id_clear_path?: string
          trustee_id_number?: string
          trustee_id_path?: string
          trustee_location?: string
          trustee_phone?: string
          updated_at?: string
          user_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "rental_verifications_laptop_id_fkey"
            columns: ["laptop_id"]
            isOneToOne: true
            referencedRelation: "laptops_for_rent"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "rental_verifications_reviewed_by_fkey"
            columns: ["reviewed_by"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "rental_verifications_user_id_fkey"
            columns: ["user_id"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
        ]
      }
      repairer_calls: {
        Row: {
          created_at: string
          id: string
          repair_id: string | null
          repairer_id: string
          status: Database["public"]["Enums"]["call_status"]
          updated_at: string
          user_id: string
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          id?: string
          repair_id?: string | null
          repairer_id: string
          status?: Database["public"]["Enums"]["call_status"]
          updated_at?: string
          user_id: string
        }
        Update: {
          created_at?: string
          id?: string
          repair_id?: string | null
          repairer_id?: string
          status?: Database["public"]["Enums"]["call_status"]
          updated_at?: string
          user_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "repairer_calls_repair_id_fkey"
            columns: ["repair_id"]
            isOneToOne: false
            referencedRelation: "repairs"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "repairer_calls_repairer_id_fkey"
            columns: ["repairer_id"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "repairer_calls_user_id_fkey"
            columns: ["user_id"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
        ]
      }
      repairer_chats: {
        Row: {
          client_id: string
          created_at: string
          id: string
          repairer_id: string
        }
        ComputedFields: never
        Insert: {
          client_id: string
          created_at?: string
          id?: string
          repairer_id: string
        }
        Update: {
          client_id?: string
          created_at?: string
          id?: string
          repairer_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "repairer_chats_client_id_fkey"
            columns: ["client_id"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "repairer_chats_repairer_id_fkey"
            columns: ["repairer_id"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
        ]
      }
      repairer_messages: {
        Row: {
          body: string
          chat_id: string
          created_at: string
          id: string
          sender_id: string
        }
        ComputedFields: never
        Insert: {
          body: string
          chat_id: string
          created_at?: string
          id?: string
          sender_id: string
        }
        Update: {
          body?: string
          chat_id?: string
          created_at?: string
          id?: string
          sender_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "repairer_messages_chat_id_fkey"
            columns: ["chat_id"]
            isOneToOne: false
            referencedRelation: "repairer_chats"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "repairer_messages_sender_id_fkey"
            columns: ["sender_id"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
        ]
      }
      repairer_profiles: {
        Row: {
          about: string | null
          address: string | null
          city: string | null
          created_at: string
          email: string | null
          full_name: string | null
          id_back_path: string | null
          id_front_path: string | null
          notes: string | null
          phone_number: string | null
          portrait_path: string | null
          reviewed_at: string | null
          reviewed_by: string | null
          shop_photo_path: string | null
          specialty: string | null
          status: Database["public"]["Enums"]["repairer_application_status"]
          updated_at: string
          user_id: string
          verified: boolean
          years_experience: number
        }
        ComputedFields: never
        Insert: {
          about?: string | null
          address?: string | null
          city?: string | null
          created_at?: string
          email?: string | null
          full_name?: string | null
          id_back_path?: string | null
          id_front_path?: string | null
          notes?: string | null
          phone_number?: string | null
          portrait_path?: string | null
          reviewed_at?: string | null
          reviewed_by?: string | null
          shop_photo_path?: string | null
          specialty?: string | null
          status?: Database["public"]["Enums"]["repairer_application_status"]
          updated_at?: string
          user_id: string
          verified?: boolean
          years_experience: number
        }
        Update: {
          about?: string | null
          address?: string | null
          city?: string | null
          created_at?: string
          email?: string | null
          full_name?: string | null
          id_back_path?: string | null
          id_front_path?: string | null
          notes?: string | null
          phone_number?: string | null
          portrait_path?: string | null
          reviewed_at?: string | null
          reviewed_by?: string | null
          shop_photo_path?: string | null
          specialty?: string | null
          status?: Database["public"]["Enums"]["repairer_application_status"]
          updated_at?: string
          user_id?: string
          verified?: boolean
          years_experience?: number
        }
        Relationships: [
          {
            foreignKeyName: "repairer_profiles_reviewed_by_fkey"
            columns: ["reviewed_by"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "repairer_profiles_user_id_fkey"
            columns: ["user_id"]
            isOneToOne: true
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
        ]
      }
      repairer_reviews: {
        Row: {
          created_at: string
          hidden_at: string | null
          hidden_reason: string | null
          id: string
          repairer_id: string
          reviewer_id: string
          stars: number
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          hidden_at?: string | null
          hidden_reason?: string | null
          id?: string
          repairer_id: string
          reviewer_id: string
          stars: number
        }
        Update: {
          created_at?: string
          hidden_at?: string | null
          hidden_reason?: string | null
          id?: string
          repairer_id?: string
          reviewer_id?: string
          stars?: number
        }
        Relationships: [
          {
            foreignKeyName: "repairer_reviews_repairer_id_fkey"
            columns: ["repairer_id"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "repairer_reviews_reviewer_id_fkey"
            columns: ["reviewer_id"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
        ]
      }
      repairs: {
        Row: {
          agency_notified_at: string | null
          city: string | null
          country: string | null
          created_at: string
          customer_outcome_notified_at: string | null
          description: string | null
          device: string | null
          email: string | null
          full_name: string | null
          id: string
          image_one: string | null
          image_two: string | null
          phone_number: string | null
          problem_tags: string | null
          quarter: string | null
          status: Database["public"]["Enums"]["repair_status"]
          updated_at: string
          user_id: string | null
          video_url: string | null
          voice_url: string | null
        }
        ComputedFields: never
        Insert: {
          agency_notified_at?: string | null
          city?: string | null
          country?: string | null
          created_at?: string
          customer_outcome_notified_at?: string | null
          description?: string | null
          device?: string | null
          email?: string | null
          full_name?: string | null
          id?: string
          image_one?: string | null
          image_two?: string | null
          phone_number?: string | null
          problem_tags?: string | null
          quarter?: string | null
          status?: Database["public"]["Enums"]["repair_status"]
          updated_at?: string
          user_id?: string | null
          video_url?: string | null
          voice_url?: string | null
        }
        Update: {
          agency_notified_at?: string | null
          city?: string | null
          country?: string | null
          created_at?: string
          customer_outcome_notified_at?: string | null
          description?: string | null
          device?: string | null
          email?: string | null
          full_name?: string | null
          id?: string
          image_one?: string | null
          image_two?: string | null
          phone_number?: string | null
          problem_tags?: string | null
          quarter?: string | null
          status?: Database["public"]["Enums"]["repair_status"]
          updated_at?: string
          user_id?: string | null
          video_url?: string | null
          voice_url?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "repairs_user_id_fkey"
            columns: ["user_id"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
        ]
      }
      reviews: {
        Row: {
          created_at: string
          hidden_at: string | null
          hidden_reason: string | null
          id: string
          notes: string | null
          number_of_stars: number
          shop_id: string
          updated_at: string
          user_id: string
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          hidden_at?: string | null
          hidden_reason?: string | null
          id?: string
          notes?: string | null
          number_of_stars: number
          shop_id: string
          updated_at?: string
          user_id: string
        }
        Update: {
          created_at?: string
          hidden_at?: string | null
          hidden_reason?: string | null
          id?: string
          notes?: string | null
          number_of_stars?: number
          shop_id?: string
          updated_at?: string
          user_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "reviews_shop_id_fkey"
            columns: ["shop_id"]
            isOneToOne: false
            referencedRelation: "shops"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "reviews_user_id_fkey"
            columns: ["user_id"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
        ]
      }
      sale_chats: {
        Row: {
          buyer_id: string
          created_at: string
          id: string
          laptop_id: string | null
          seller_id: string
        }
        ComputedFields: never
        Insert: {
          buyer_id: string
          created_at?: string
          id?: string
          laptop_id?: string | null
          seller_id: string
        }
        Update: {
          buyer_id?: string
          created_at?: string
          id?: string
          laptop_id?: string | null
          seller_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "sale_chats_buyer_id_fkey"
            columns: ["buyer_id"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "sale_chats_laptop_id_fkey"
            columns: ["laptop_id"]
            isOneToOne: false
            referencedRelation: "laptops_for_sale"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "sale_chats_seller_id_fkey"
            columns: ["seller_id"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
        ]
      }
      sale_listing_likes: {
        Row: {
          actor_key: string
          created_at: string
          listing_id: string
          user_id: string | null
        }
        ComputedFields: never
        Insert: {
          actor_key: string
          created_at?: string
          listing_id: string
          user_id?: string | null
        }
        Update: {
          actor_key?: string
          created_at?: string
          listing_id?: string
          user_id?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "sale_listing_likes_listing_id_fkey"
            columns: ["listing_id"]
            isOneToOne: false
            referencedRelation: "laptops_for_sale"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "sale_listing_likes_user_id_fkey"
            columns: ["user_id"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
        ]
      }
      sale_listing_shares: {
        Row: {
          actor_key: string
          created_at: string
          listing_id: string
          user_id: string | null
        }
        ComputedFields: never
        Insert: {
          actor_key: string
          created_at?: string
          listing_id: string
          user_id?: string | null
        }
        Update: {
          actor_key?: string
          created_at?: string
          listing_id?: string
          user_id?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "sale_listing_shares_listing_id_fkey"
            columns: ["listing_id"]
            isOneToOne: false
            referencedRelation: "laptops_for_sale"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "sale_listing_shares_user_id_fkey"
            columns: ["user_id"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
        ]
      }
      sale_listing_views: {
        Row: {
          actor_key: string
          created_at: string
          listing_id: string
          user_id: string | null
        }
        ComputedFields: never
        Insert: {
          actor_key: string
          created_at?: string
          listing_id: string
          user_id?: string | null
        }
        Update: {
          actor_key?: string
          created_at?: string
          listing_id?: string
          user_id?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "sale_listing_views_listing_id_fkey"
            columns: ["listing_id"]
            isOneToOne: false
            referencedRelation: "laptops_for_sale"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "sale_listing_views_user_id_fkey"
            columns: ["user_id"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
        ]
      }
      sale_messages: {
        Row: {
          body: string
          chat_id: string
          created_at: string
          id: string
          sender_id: string
        }
        ComputedFields: never
        Insert: {
          body: string
          chat_id: string
          created_at?: string
          id?: string
          sender_id: string
        }
        Update: {
          body?: string
          chat_id?: string
          created_at?: string
          id?: string
          sender_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "sale_messages_chat_id_fkey"
            columns: ["chat_id"]
            isOneToOne: false
            referencedRelation: "sale_chats"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "sale_messages_sender_id_fkey"
            columns: ["sender_id"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
        ]
      }
      support_ticket_notes: {
        Row: {
          author_id: string | null
          body: string
          created_at: string
          id: string
          internal: boolean
          ticket_id: string
        }
        Insert: {
          author_id?: string | null
          body: string
          created_at?: string
          id?: string
          internal?: boolean
          ticket_id: string
        }
        Update: {
          author_id?: string | null
          body?: string
          created_at?: string
          id?: string
          internal?: boolean
          ticket_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "support_ticket_notes_author_id_fkey"
            columns: ["author_id"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "support_ticket_notes_ticket_id_fkey"
            columns: ["ticket_id"]
            isOneToOne: false
            referencedRelation: "support_tickets"
            referencedColumns: ["id"]
          },
        ]
      }
      support_tickets: {
        Row: {
          body: string
          created_at: string
          id: string
          kind: Database["public"]["Enums"]["support_ticket_kind"]
          purchase_id: string | null
          status: Database["public"]["Enums"]["support_ticket_status"]
          subject: string
          updated_at: string
          user_id: string
        }
        Insert: {
          body: string
          created_at?: string
          id?: string
          kind?: Database["public"]["Enums"]["support_ticket_kind"]
          purchase_id?: string | null
          status?: Database["public"]["Enums"]["support_ticket_status"]
          subject: string
          updated_at?: string
          user_id: string
        }
        Update: {
          body?: string
          created_at?: string
          id?: string
          kind?: Database["public"]["Enums"]["support_ticket_kind"]
          purchase_id?: string | null
          status?: Database["public"]["Enums"]["support_ticket_status"]
          subject?: string
          updated_at?: string
          user_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "support_tickets_purchase_id_fkey"
            columns: ["purchase_id"]
            isOneToOne: false
            referencedRelation: "user_bought_laptops"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "support_tickets_user_id_fkey"
            columns: ["user_id"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
        ]
      }
      site_announcements: {
        Row: {
          body: string
          created_at: string
          created_by: string | null
          expires_at: string | null
          id: string
          published_at: string | null
          status: string
          title: string
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          body: string
          created_at?: string
          created_by?: string | null
          expires_at?: string | null
          id?: string
          published_at?: string | null
          status?: string
          title: string
          updated_at?: string
        }
        Update: {
          body?: string
          created_at?: string
          created_by?: string | null
          expires_at?: string | null
          id?: string
          published_at?: string | null
          status?: string
          title?: string
          updated_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "site_announcements_created_by_fkey"
            columns: ["created_by"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
        ]
      }
      staff_security_events: {
        Row: {
          actor_id: string | null
          created_at: string
          detail: NonNullable<Json>
          event: string
          id: string
        }
        ComputedFields: never
        Insert: {
          actor_id?: string | null
          created_at?: string
          detail?: NonNullable<Json>
          event: string
          id?: string
        }
        Update: {
          actor_id?: string | null
          created_at?: string
          detail?: NonNullable<Json>
          event?: string
          id?: string
        }
        Relationships: [
          {
            foreignKeyName: "staff_security_events_actor_id_fkey"
            columns: ["actor_id"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
        ]
      }
      shops: {
        Row: {
          about: string | null
          avatar_url: string | null
          created_at: string
          email: string | null
          id: string
          latitude: number | null
          logo_url: string | null
          longitude: number | null
          name: string
          phone: string | null
          physical_address: string | null
          quarter: string | null
          shop_image_url: string | null
          town: string | null
          updated_at: string
          user_id: string
        }
        ComputedFields: never
        Insert: {
          about?: string | null
          avatar_url?: string | null
          created_at?: string
          email?: string | null
          id?: string
          latitude?: number | null
          logo_url?: string | null
          longitude?: number | null
          name: string
          phone?: string | null
          physical_address?: string | null
          quarter?: string | null
          shop_image_url?: string | null
          town?: string | null
          updated_at?: string
          user_id: string
        }
        Update: {
          about?: string | null
          avatar_url?: string | null
          created_at?: string
          email?: string | null
          id?: string
          latitude?: number | null
          logo_url?: string | null
          longitude?: number | null
          name?: string
          phone?: string | null
          physical_address?: string | null
          quarter?: string | null
          shop_image_url?: string | null
          town?: string | null
          updated_at?: string
          user_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "shops_user_id_fkey"
            columns: ["user_id"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
        ]
      }
      user_bought_laptops: {
        Row: {
          availability_confirmed_at: string | null
          availability_confirmed_by: string | null
          buyer_email: string | null
          buyer_name: string | null
          buyer_phone: string | null
          cancel_reason: string | null
          cancelled_at: string | null
          commission_percent: number | null
          created_at: string
          delivery_address: string | null
          delivery_fee_xaf: number
          delivery_landmark: string | null
          delivery_mode: string | null
          delivery_town: string | null
          gateway_fee_xaf: number
          id: string
          laptop_for_sale_id: string
          listing_price_xaf: number | null
          order_ref: string | null
          paid_at: string | null
          payment_method: Database["public"]["Enums"]["payment_method"]
          platform_commission_xaf: number | null
          shop_id: string | null
          status: Database["public"]["Enums"]["purchase_status"]
          total_amount_xaf: number | null
          updated_at: string
          user_id: string
          vendor_earnings_xaf: number | null
          vendor_id: string | null
        }
        ComputedFields: never
        Insert: {
          availability_confirmed_at?: string | null
          availability_confirmed_by?: string | null
          buyer_email?: string | null
          buyer_name?: string | null
          buyer_phone?: string | null
          cancel_reason?: string | null
          cancelled_at?: string | null
          commission_percent?: number | null
          created_at?: string
          delivery_address?: string | null
          delivery_fee_xaf?: number
          delivery_landmark?: string | null
          delivery_mode?: string | null
          delivery_town?: string | null
          gateway_fee_xaf?: number
          id?: string
          laptop_for_sale_id: string
          listing_price_xaf?: number | null
          order_ref?: string | null
          paid_at?: string | null
          payment_method: Database["public"]["Enums"]["payment_method"]
          platform_commission_xaf?: number | null
          shop_id?: string | null
          status?: Database["public"]["Enums"]["purchase_status"]
          total_amount_xaf?: number | null
          updated_at?: string
          user_id: string
          vendor_earnings_xaf?: number | null
          vendor_id?: string | null
        }
        Update: {
          availability_confirmed_at?: string | null
          availability_confirmed_by?: string | null
          buyer_email?: string | null
          buyer_name?: string | null
          buyer_phone?: string | null
          cancel_reason?: string | null
          cancelled_at?: string | null
          commission_percent?: number | null
          created_at?: string
          delivery_address?: string | null
          delivery_fee_xaf?: number
          delivery_landmark?: string | null
          delivery_mode?: string | null
          delivery_town?: string | null
          gateway_fee_xaf?: number
          id?: string
          laptop_for_sale_id?: string
          listing_price_xaf?: number | null
          order_ref?: string | null
          paid_at?: string | null
          payment_method?: Database["public"]["Enums"]["payment_method"]
          platform_commission_xaf?: number | null
          shop_id?: string | null
          status?: Database["public"]["Enums"]["purchase_status"]
          total_amount_xaf?: number | null
          updated_at?: string
          user_id?: string
          vendor_earnings_xaf?: number | null
          vendor_id?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "user_bought_laptops_availability_confirmed_by_fkey"
            columns: ["availability_confirmed_by"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "user_bought_laptops_laptop_for_sale_id_fkey"
            columns: ["laptop_for_sale_id"]
            isOneToOne: false
            referencedRelation: "laptops_for_sale"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "user_bought_laptops_shop_id_fkey"
            columns: ["shop_id"]
            isOneToOne: false
            referencedRelation: "shops"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "user_bought_laptops_user_id_fkey"
            columns: ["user_id"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "user_bought_laptops_vendor_id_fkey"
            columns: ["vendor_id"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
        ]
      }
      user_rented_laptops: {
        Row: {
          amount: number | null
          back_id: string | null
          created_at: string
          duration: number
          face_id_1: string | null
          face_id_2: string | null
          front_id: string | null
          id: string
          rented_laptop_id: string
          status: Database["public"]["Enums"]["rental_status"]
          updated_at: string
          user_id: string
        }
        ComputedFields: never
        Insert: {
          amount?: number | null
          back_id?: string | null
          created_at?: string
          duration: number
          face_id_1?: string | null
          face_id_2?: string | null
          front_id?: string | null
          id?: string
          rented_laptop_id: string
          status?: Database["public"]["Enums"]["rental_status"]
          updated_at?: string
          user_id: string
        }
        Update: {
          amount?: number | null
          back_id?: string | null
          created_at?: string
          duration?: number
          face_id_1?: string | null
          face_id_2?: string | null
          front_id?: string | null
          id?: string
          rented_laptop_id?: string
          status?: Database["public"]["Enums"]["rental_status"]
          updated_at?: string
          user_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "user_rented_laptops_rented_laptop_id_fkey"
            columns: ["rented_laptop_id"]
            isOneToOne: false
            referencedRelation: "laptops_for_rent"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "user_rented_laptops_user_id_fkey"
            columns: ["user_id"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
        ]
      }
      users: {
        Row: {
          address: string | null
          avatar_url: string | null
          created_at: string
          email: string | null
          first_name: string | null
          id: string
          last_name: string | null
          phone_number: string | null
          role: Database["public"]["Enums"]["user_role"]
          suspended_at: string | null
          suspension_reason: string | null
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          address?: string | null
          avatar_url?: string | null
          created_at?: string
          email?: string | null
          first_name?: string | null
          id: string
          last_name?: string | null
          phone_number?: string | null
          role?: Database["public"]["Enums"]["user_role"]
          suspended_at?: string | null
          suspension_reason?: string | null
          updated_at?: string
        }
        Update: {
          address?: string | null
          avatar_url?: string | null
          created_at?: string
          email?: string | null
          first_name?: string | null
          id?: string
          last_name?: string | null
          phone_number?: string | null
          role?: Database["public"]["Enums"]["user_role"]
          suspended_at?: string | null
          suspension_reason?: string | null
          updated_at?: string
        }
        Relationships: []
      }
      vendor_payout_methods: {
        Row: {
          created_at: string
          id: string
          is_default: boolean
          label: string | null
          medium: Database["public"]["Enums"]["payout_medium"]
          phone: string
          updated_at: string
          vendor_id: string
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          id?: string
          is_default?: boolean
          label?: string | null
          medium: Database["public"]["Enums"]["payout_medium"]
          phone: string
          updated_at?: string
          vendor_id: string
        }
        Update: {
          created_at?: string
          id?: string
          is_default?: boolean
          label?: string | null
          medium?: Database["public"]["Enums"]["payout_medium"]
          phone?: string
          updated_at?: string
          vendor_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "vendor_payout_methods_vendor_id_fkey"
            columns: ["vendor_id"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
        ]
      }
      vendor_wallets: {
        Row: {
          available_balance_xaf: number
          created_at: string
          id: string
          pending_balance_xaf: number
          total_earned_xaf: number
          updated_at: string
          vendor_id: string
          withdrawal_pending_balance_xaf: number
        }
        ComputedFields: never
        Insert: {
          available_balance_xaf?: number
          created_at?: string
          id?: string
          pending_balance_xaf?: number
          total_earned_xaf?: number
          updated_at?: string
          vendor_id: string
          withdrawal_pending_balance_xaf?: number
        }
        Update: {
          available_balance_xaf?: number
          created_at?: string
          id?: string
          pending_balance_xaf?: number
          total_earned_xaf?: number
          updated_at?: string
          vendor_id?: string
          withdrawal_pending_balance_xaf?: number
        }
        Relationships: [
          {
            foreignKeyName: "vendor_wallets_vendor_id_fkey"
            columns: ["vendor_id"]
            isOneToOne: true
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
        ]
      }
      wallet_transactions: {
        Row: {
          amount_xaf: number
          balance_field: string
          created_at: string
          created_by: string | null
          description: string | null
          id: string
          new_balance_xaf: number
          payment_id: string | null
          previous_balance_xaf: number
          purchase_id: string | null
          status: Database["public"]["Enums"]["wallet_txn_status"]
          txn_type: Database["public"]["Enums"]["wallet_txn_type"]
          unique_reference: string
          user_id: string | null
          wallet_id: string | null
          withdrawal_id: string | null
        }
        ComputedFields: never
        Insert: {
          amount_xaf: number
          balance_field: string
          created_at?: string
          created_by?: string | null
          description?: string | null
          id?: string
          new_balance_xaf: number
          payment_id?: string | null
          previous_balance_xaf: number
          purchase_id?: string | null
          status?: Database["public"]["Enums"]["wallet_txn_status"]
          txn_type: Database["public"]["Enums"]["wallet_txn_type"]
          unique_reference: string
          user_id?: string | null
          wallet_id?: string | null
          withdrawal_id?: string | null
        }
        Update: {
          amount_xaf?: number
          balance_field?: string
          created_at?: string
          created_by?: string | null
          description?: string | null
          id?: string
          new_balance_xaf?: number
          payment_id?: string | null
          previous_balance_xaf?: number
          purchase_id?: string | null
          status?: Database["public"]["Enums"]["wallet_txn_status"]
          txn_type?: Database["public"]["Enums"]["wallet_txn_type"]
          unique_reference?: string
          user_id?: string | null
          wallet_id?: string | null
          withdrawal_id?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "wallet_transactions_created_by_fkey"
            columns: ["created_by"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "wallet_transactions_payment_id_fkey"
            columns: ["payment_id"]
            isOneToOne: false
            referencedRelation: "payments"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "wallet_transactions_purchase_id_fkey"
            columns: ["purchase_id"]
            isOneToOne: false
            referencedRelation: "user_bought_laptops"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "wallet_transactions_user_id_fkey"
            columns: ["user_id"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "wallet_transactions_wallet_id_fkey"
            columns: ["wallet_id"]
            isOneToOne: false
            referencedRelation: "vendor_wallets"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "wallet_transactions_withdrawal_id_fkey"
            columns: ["withdrawal_id"]
            isOneToOne: false
            referencedRelation: "withdrawals"
            referencedColumns: ["id"]
          },
        ]
      }
      withdrawals: {
        Row: {
          amount_xaf: number
          awaiting_funds: boolean
          confirmed_at: string | null
          created_at: string
          external_id: string
          fapshi_error: string | null
          fapshi_trans_id: string | null
          id: string
          initiated_at: string | null
          medium: Database["public"]["Enums"]["payout_medium"]
          phone: string
          raw_status_payload: Json | null
          status: Database["public"]["Enums"]["withdrawal_status"]
          updated_at: string
          vendor_id: string
          wallet_id: string
        }
        ComputedFields: never
        Insert: {
          amount_xaf: number
          awaiting_funds?: boolean
          confirmed_at?: string | null
          created_at?: string
          external_id: string
          fapshi_error?: string | null
          fapshi_trans_id?: string | null
          id?: string
          initiated_at?: string | null
          medium: Database["public"]["Enums"]["payout_medium"]
          phone: string
          raw_status_payload?: Json | null
          status?: Database["public"]["Enums"]["withdrawal_status"]
          updated_at?: string
          vendor_id: string
          wallet_id: string
        }
        Update: {
          amount_xaf?: number
          awaiting_funds?: boolean
          confirmed_at?: string | null
          created_at?: string
          external_id?: string
          fapshi_error?: string | null
          fapshi_trans_id?: string | null
          id?: string
          initiated_at?: string | null
          medium?: Database["public"]["Enums"]["payout_medium"]
          phone?: string
          raw_status_payload?: Json | null
          status?: Database["public"]["Enums"]["withdrawal_status"]
          updated_at?: string
          vendor_id?: string
          wallet_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "withdrawals_vendor_id_fkey"
            columns: ["vendor_id"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "withdrawals_wallet_id_fkey"
            columns: ["wallet_id"]
            isOneToOne: false
            referencedRelation: "vendor_wallets"
            referencedColumns: ["id"]
          },
        ]
      }
    }
    Views: {
      [_ in never]: never
    }
    Functions: {
      _begin_purchase_mutation: {
        Args: Record<PropertyKey, never>
        Returns: undefined
      }
      _begin_wallet_mutation: {
        Args: Record<PropertyKey, never>
        Returns: undefined
      }
      admin_review_kyc: {
        Args: { p_decision: string; p_reason: string; p_user_id: string }
        Returns: {
          back_id_image: string | null
          created_at: string
          front_facing_image: string | null
          front_id_image: string | null
          id: string
          reviewed_at: string | null
          reviewed_by: string | null
          status: Database["public"]["Enums"]["kyc_status"]
          updated_at: string
          user_id: string
        }
        SetofOptions: {
          from: "*"
          to: "kyc"
          isOneToOne: true
          isSetofReturn: false
        }
      }
      admin_set_sale_availability: {
        Args: { p_available: boolean; p_listing_id: string; p_reason: string }
        Returns: {
          brand: string | null
          condition: Database["public"]["Enums"]["laptop_condition"]
          condition_grade: string
          created_at: string
          currency: string
          description: string | null
          graphics_card: string | null
          id: string
          image_four: string | null
          image_one: string | null
          image_three: string | null
          image_two: string | null
          is_available: boolean
          like_count: number
          lowest_amount: number | null
          model: string | null
          model_3d_url: string | null
          name: string | null
          negotiable: boolean
          operating_system: string | null
          price: number
          processor: string | null
          processor_speed: string | null
          quarter: string | null
          ram: string | null
          share_count: number
          shipping_available: boolean
          shipping_cost: number | null
          shop_id: string | null
          storage: string | null
          storage_type: Database["public"]["Enums"]["storage_drive_type"] | null
          town: string | null
          updated_at: string
          user_id: string
          view_count: number
        }
        SetofOptions: {
          from: "*"
          to: "laptops_for_sale"
          isOneToOne: true
          isSetofReturn: false
        }
      }
      admin_set_user_role: {
        Args: {
          p_reason: string
          p_role: Database["public"]["Enums"]["user_role"]
          p_user_id: string
        }
        Returns: {
          address: string | null
          avatar_url: string | null
          created_at: string
          email: string | null
          first_name: string | null
          id: string
          last_name: string | null
          phone_number: string | null
          role: Database["public"]["Enums"]["user_role"]
          suspended_at: string | null
          suspension_reason: string | null
          updated_at: string
        }
        SetofOptions: {
          from: "*"
          to: "users"
          isOneToOne: true
          isSetofReturn: false
        }
      }
      admin_set_user_suspension: {
        Args: { p_reason: string; p_suspended: boolean; p_user_id: string }
        Returns: {
          address: string | null
          avatar_url: string | null
          created_at: string
          email: string | null
          first_name: string | null
          id: string
          last_name: string | null
          phone_number: string | null
          role: Database["public"]["Enums"]["user_role"]
          suspended_at: string | null
          suspension_reason: string | null
          updated_at: string
        }
        SetofOptions: {
          from: "*"
          to: "users"
          isOneToOne: true
          isSetofReturn: false
        }
      }
      admin_add_support_note: {
        Args: { p_body: string; p_internal?: boolean; p_ticket_id: string }
        Returns: {
          author_id: string | null
          body: string
          created_at: string
          id: string
          internal: boolean
          ticket_id: string
        }
      }
      admin_cancel_order: {
        Args: { p_purchase_id: string; p_reason: string }
        Returns: Database["public"]["Tables"]["user_bought_laptops"]["Row"]
      }
      admin_set_rental_booking_status: {
        Args: { p_booking_id: string; p_reason: string; p_status: string }
        Returns: Database["public"]["Tables"]["user_rented_laptops"]["Row"]
      }
      admin_set_repair_status: {
        Args: { p_reason: string; p_repair_id: string; p_status: string }
        Returns: Database["public"]["Tables"]["repairs"]["Row"]
      }
      admin_set_support_status: {
        Args: { p_reason: string; p_status: string; p_ticket_id: string }
        Returns: Database["public"]["Tables"]["support_tickets"]["Row"]
      }
      admin_clear_listing_model: {
        Args: { p_listing_id: string; p_reason: string }
        Returns: Database["public"]["Tables"]["laptops_for_sale"]["Row"]
        SetofOptions: {
          from: "*"
          to: "laptops_for_sale"
          isOneToOne: true
          isSetofReturn: false
        }
      }
      admin_save_announcement: {
        Args: {
          p_body: string
          p_expires_at?: string | null
          p_id?: string | null
          p_title: string
        }
        Returns: Database["public"]["Tables"]["site_announcements"]["Row"]
        SetofOptions: {
          from: "*"
          to: "site_announcements"
          isOneToOne: true
          isSetofReturn: false
        }
      }
      admin_set_announcement_status: {
        Args: { p_id: string; p_reason: string; p_status: string }
        Returns: Database["public"]["Tables"]["site_announcements"]["Row"]
        SetofOptions: {
          from: "*"
          to: "site_announcements"
          isOneToOne: true
          isSetofReturn: false
        }
      }
      admin_set_review_hidden: {
        Args: { p_hidden: boolean; p_kind: string; p_reason: string; p_review_id: string }
        Returns: undefined
      }
      admin_update_platform_settings: {
        Args: {
          p_commission_percent: number
          p_gateway_fee_percent: number
          p_max_withdrawal_xaf: number
          p_min_withdrawal_xaf: number
          p_payout_balance_warning_xaf: number
          p_reason: string
        }
        Returns: Database["public"]["Tables"]["platform_settings"]["Row"]
        SetofOptions: {
          from: "*"
          to: "platform_settings"
          isOneToOne: true
          isSetofReturn: false
        }
      }
      record_staff_security_event: {
        Args: { p_detail?: Json; p_event: string }
        Returns: Database["public"]["Tables"]["staff_security_events"]["Row"]
        SetofOptions: {
          from: "*"
          to: "staff_security_events"
          isOneToOne: true
          isSetofReturn: false
        }
      }
      apply_as_repairer: {
        Args: {
          about: string
          address: string
          email: string
          full_name: string
          id_back_path: string
          id_front_path: string
          notes: string
          phone_number: string
          portrait_path: string
          shop_photo_path: string
          years_experience: number
        }
        Returns: undefined
      }
      attach_fapshi_payment_initiation: {
        Args: {
          p_fapshi_trans_id: string
          p_payment_id: string
          p_payment_link: string
        }
        Returns: {
          amount_xaf: number
          buyer_id: string
          confirmed_at: string | null
          created_at: string
          currency: string
          external_id: string
          fapshi_financial_trans_id: string | null
          fapshi_medium: string | null
          fapshi_revenue_xaf: number | null
          fapshi_trans_id: string | null
          id: string
          initiated_at: string
          payment_link: string | null
          payment_method: Database["public"]["Enums"]["payment_method"] | null
          purchase_id: string
          raw_status_payload: Json | null
          status: Database["public"]["Enums"]["payment_status"]
          updated_at: string
        }
        SetofOptions: {
          from: "*"
          to: "payments"
          isOneToOne: true
          isSetofReturn: false
        }
      }
      attach_fapshi_payout: {
        Args: { p_fapshi_trans_id: string; p_withdrawal_id: string }
        Returns: {
          amount_xaf: number
          awaiting_funds: boolean
          confirmed_at: string | null
          created_at: string
          external_id: string
          fapshi_error: string | null
          fapshi_trans_id: string | null
          id: string
          initiated_at: string | null
          medium: Database["public"]["Enums"]["payout_medium"]
          phone: string
          raw_status_payload: Json | null
          status: Database["public"]["Enums"]["withdrawal_status"]
          updated_at: string
          vendor_id: string
          wallet_id: string
        }
        SetofOptions: {
          from: "*"
          to: "withdrawals"
          isOneToOne: true
          isSetofReturn: false
        }
      }
      claim_repair: { Args: { repair_id: string }; Returns: undefined }
      complete_withdrawal_success: {
        Args: {
          p_amount_xaf?: number
          p_fapshi_trans_id: string
          p_raw_payload?: Json
        }
        Returns: Json
      }
      compute_order_amounts: {
        Args: {
          commission_percent: number
          delivery_fee_xaf: number
          gateway_fee_percent: number
          listing_price_xaf: number
        }
        Returns: {
          gateway_fee: number
          platform_commission: number
          total_amount: number
          vendor_earnings: number
        }[]
      }
      confirm_payment_success: {
        Args: {
          p_amount_xaf: number
          p_external_id?: string
          p_fapshi_trans_id: string
          p_financial_trans_id?: string
          p_medium?: string
          p_raw_payload?: Json
          p_revenue_xaf?: number
        }
        Returns: Json
      }
      confirm_purchase_availability: {
        Args: { p_delivery_fee_xaf?: number; p_purchase_id: string }
        Returns: {
          availability_confirmed_at: string | null
          availability_confirmed_by: string | null
          buyer_email: string | null
          buyer_name: string | null
          buyer_phone: string | null
          cancel_reason: string | null
          cancelled_at: string | null
          commission_percent: number | null
          created_at: string
          delivery_address: string | null
          delivery_fee_xaf: number
          delivery_landmark: string | null
          delivery_mode: string | null
          delivery_town: string | null
          gateway_fee_xaf: number
          id: string
          laptop_for_sale_id: string
          listing_price_xaf: number | null
          order_ref: string | null
          paid_at: string | null
          payment_method: Database["public"]["Enums"]["payment_method"]
          platform_commission_xaf: number | null
          shop_id: string | null
          status: Database["public"]["Enums"]["purchase_status"]
          total_amount_xaf: number | null
          updated_at: string
          user_id: string
          vendor_earnings_xaf: number | null
          vendor_id: string | null
        }
        SetofOptions: {
          from: "*"
          to: "user_bought_laptops"
          isOneToOne: true
          isSetofReturn: false
        }
      }
      create_buy_request: {
        Args: {
          p_buyer_email?: string
          p_buyer_name?: string
          p_buyer_phone?: string
          p_delivery_address?: string
          p_delivery_fee_xaf?: number
          p_delivery_landmark?: string
          p_delivery_mode: string
          p_delivery_town?: string
          p_laptop_id: string
        }
        Returns: {
          availability_confirmed_at: string | null
          availability_confirmed_by: string | null
          buyer_email: string | null
          buyer_name: string | null
          buyer_phone: string | null
          cancel_reason: string | null
          cancelled_at: string | null
          commission_percent: number | null
          created_at: string
          delivery_address: string | null
          delivery_fee_xaf: number
          delivery_landmark: string | null
          delivery_mode: string | null
          delivery_town: string | null
          gateway_fee_xaf: number
          id: string
          laptop_for_sale_id: string
          listing_price_xaf: number | null
          order_ref: string | null
          paid_at: string | null
          payment_method: Database["public"]["Enums"]["payment_method"]
          platform_commission_xaf: number | null
          shop_id: string | null
          status: Database["public"]["Enums"]["purchase_status"]
          total_amount_xaf: number | null
          updated_at: string
          user_id: string
          vendor_earnings_xaf: number | null
          vendor_id: string | null
        }
        SetofOptions: {
          from: "*"
          to: "user_bought_laptops"
          isOneToOne: true
          isSetofReturn: false
        }
      }
      current_user_role: {
        Args: Record<PropertyKey, never>
        Returns: Database["public"]["Enums"]["user_role"]
      }
      display_names: {
        Args: { ids: string[] }
        Returns: {
          first_name: string
          id: string
          last_name: string
        }[]
      }
      ensure_vendor_wallet: {
        Args: { p_vendor_id: string }
        Returns: {
          available_balance_xaf: number
          created_at: string
          id: string
          pending_balance_xaf: number
          total_earned_xaf: number
          updated_at: string
          vendor_id: string
          withdrawal_pending_balance_xaf: number
        }
        SetofOptions: {
          from: "*"
          to: "vendor_wallets"
          isOneToOne: true
          isSetofReturn: false
        }
      }
      fail_withdrawal: {
        Args: {
          p_error?: string
          p_fapshi_trans_id?: string
          p_raw_payload?: Json
          p_withdrawal_id?: string
        }
        Returns: Json
      }
      generate_order_ref: { Args: Record<PropertyKey, never>; Returns: string }
      is_approved_repairer: { Args: { target_id: string }; Returns: boolean }
      is_staff: { Args: Record<PropertyKey, never>; Returns: boolean }
      list_approved_repairers: {
        Args: Record<PropertyKey, never>
        Returns: {
          city: string
          first_name: string
          last_name: string
          specialty: string
          user_id: string
          verified: boolean
        }[]
      }
      list_pending_buy_requests: {
        Args: Record<PropertyKey, never>
        Returns: Json
      }
      list_pending_inspections: {
        Args: Record<PropertyKey, never>
        Returns: Json
      }
      list_pending_rentals: { Args: Record<PropertyKey, never>; Returns: Json }
      list_repairer_applications: {
        Args: Record<PropertyKey, never>
        Returns: {
          about: string
          address: string
          city: string
          created_at: string
          email: string
          first_name: string
          full_name: string
          id_back_path: string
          id_front_path: string
          last_name: string
          notes: string
          phone_number: string
          portrait_path: string
          shop_photo_path: string
          specialty: string
          status: string
          user_id: string
          years_experience: number
        }[]
      }
      list_repairers: {
        Args: Record<PropertyKey, never>
        Returns: {
          avatar_url: string
          city: string
          first_name: string
          id: string
          joined_at: string
          last_name: string
          rating: number
          rating_count: number
          specialty: string
          verified: boolean
          years_experience: number
        }[]
      }
      list_sale_listing_likes: {
        Args: { p_visitor_id?: string }
        Returns: string[]
      }
      mark_payment_status: {
        Args: {
          p_fapshi_trans_id: string
          p_raw_payload?: Json
          p_status: Database["public"]["Enums"]["payment_status"]
        }
        Returns: {
          amount_xaf: number
          buyer_id: string
          confirmed_at: string | null
          created_at: string
          currency: string
          external_id: string
          fapshi_financial_trans_id: string | null
          fapshi_medium: string | null
          fapshi_revenue_xaf: number | null
          fapshi_trans_id: string | null
          id: string
          initiated_at: string
          payment_link: string | null
          payment_method: Database["public"]["Enums"]["payment_method"] | null
          purchase_id: string
          raw_status_payload: Json | null
          status: Database["public"]["Enums"]["payment_status"]
          updated_at: string
        }
        SetofOptions: {
          from: "*"
          to: "payments"
          isOneToOne: true
          isSetofReturn: false
        }
      }
      mark_withdrawal_awaiting_funds: {
        Args: { p_withdrawal_id: string }
        Returns: {
          amount_xaf: number
          awaiting_funds: boolean
          confirmed_at: string | null
          created_at: string
          external_id: string
          fapshi_error: string | null
          fapshi_trans_id: string | null
          id: string
          initiated_at: string | null
          medium: Database["public"]["Enums"]["payout_medium"]
          phone: string
          raw_status_payload: Json | null
          status: Database["public"]["Enums"]["withdrawal_status"]
          updated_at: string
          vendor_id: string
          wallet_id: string
        }
        SetofOptions: {
          from: "*"
          to: "withdrawals"
          isOneToOne: true
          isSetofReturn: false
        }
      }
      message_shares_contact: { Args: { body: string }; Returns: boolean }
      open_repairer_chat: { Args: { target_id: string }; Returns: string }
      open_support_ticket: {
        Args: { p_body: string; p_kind: string; p_order_ref?: string; p_subject: string }
        Returns: Database["public"]["Tables"]["support_tickets"]["Row"]
      }
      open_sale_chat: {
        Args: { laptop?: string; seller: string }
        Returns: string
      }
      prepare_fapshi_payment: {
        Args: { p_purchase_id: string }
        Returns: {
          amount_xaf: number
          buyer_id: string
          confirmed_at: string | null
          created_at: string
          currency: string
          external_id: string
          fapshi_financial_trans_id: string | null
          fapshi_medium: string | null
          fapshi_revenue_xaf: number | null
          fapshi_trans_id: string | null
          id: string
          initiated_at: string
          payment_link: string | null
          payment_method: Database["public"]["Enums"]["payment_method"] | null
          purchase_id: string
          raw_status_payload: Json | null
          status: Database["public"]["Enums"]["payment_status"]
          updated_at: string
        }
        SetofOptions: {
          from: "*"
          to: "payments"
          isOneToOne: true
          isSetofReturn: false
        }
      }
      record_payment_webhook: {
        Args: {
          p_fapshi_trans_id: string
          p_payload: Json
          p_status: string
          p_trans_type: string
        }
        Returns: {
          created_at: string
          error_message: string | null
          fapshi_trans_id: string
          id: string
          idempotency_key: string | null
          payload: NonNullable<Json>
          payment_id: string | null
          processed_at: string | null
          processing_status: string
          status: string
          trans_type: string | null
          withdrawal_id: string | null
        }
        SetofOptions: {
          from: "*"
          to: "payment_webhook_events"
          isOneToOne: true
          isSetofReturn: false
        }
      }
      record_sale_listing_share: {
        Args: { p_listing_id: string; p_visitor_id?: string }
        Returns: number
      }
      record_sale_listing_view: {
        Args: { p_listing_id: string; p_visitor_id?: string }
        Returns: number
      }
      reserve_withdrawal: {
        Args: {
          p_amount_xaf: number
          p_medium: Database["public"]["Enums"]["payout_medium"]
          p_phone: string
        }
        Returns: {
          amount_xaf: number
          awaiting_funds: boolean
          confirmed_at: string | null
          created_at: string
          external_id: string
          fapshi_error: string | null
          fapshi_trans_id: string | null
          id: string
          initiated_at: string | null
          medium: Database["public"]["Enums"]["payout_medium"]
          phone: string
          raw_status_payload: Json | null
          status: Database["public"]["Enums"]["withdrawal_status"]
          updated_at: string
          vendor_id: string
          wallet_id: string
        }
        SetofOptions: {
          from: "*"
          to: "withdrawals"
          isOneToOne: true
          isSetofReturn: false
        }
      }
      review_computer_inspection: {
        Args: {
          p_decision: string
          p_notes?: string
          p_purchase_id: string
          p_rejection_reason?: string
        }
        Returns: {
          buyer_id: string
          created_at: string
          id: string
          laptop_for_sale_id: string
          notes: string | null
          purchase_id: string
          rejection_reason: string | null
          reviewed_at: string | null
          reviewed_by: string | null
          status: Database["public"]["Enums"]["inspection_status"]
          updated_at: string
          vendor_earnings_xaf: number
          vendor_id: string
        }
        SetofOptions: {
          from: "*"
          to: "computer_inspections"
          isOneToOne: true
          isSetofReturn: false
        }
      }
      review_rental_listing: {
        Args: { decision: string; target_id: string }
        Returns: undefined
      }
      review_repairer: {
        Args: { decision: string; target_id: string }
        Returns: undefined
      }
      round_percent_xaf: {
        Args: { amount_xaf: number; percent: number }
        Returns: number
      }
      sale_listing_actor_key: {
        Args: { p_visitor_id: string }
        Returns: string
      }
      set_repairer_verified: {
        Args: { is_verified: boolean; target_id: string }
        Returns: undefined
      }
      toggle_sale_listing_like: {
        Args: { p_listing_id: string; p_visitor_id?: string }
        Returns: Json
      }
      update_platform_commission_percent: {
        Args: { p_percent: number }
        Returns: {
          commission_percent: number
          gateway_fee_percent: number
          id: number
          max_withdrawal_xaf: number
          min_withdrawal_xaf: number
          payout_balance_warning_xaf: number
          updated_at: string
          updated_by: string | null
        }
        SetofOptions: {
          from: "*"
          to: "platform_settings"
          isOneToOne: true
          isSetofReturn: false
        }
      }
    }
    Enums: {
      call_status: "initiated" | "accepted" | "completed" | "cancelled"
      inspection_status: "pending_inspection" | "approved" | "rejected"
      kyc_status: "pending" | "approved" | "rejected"
      laptop_condition: "new" | "used"
      payment_method: "OM" | "MoMo" | "cash"
      payment_status:
        | "created"
        | "pending"
        | "successful"
        | "failed"
        | "expired"
        | "cancelled"
      payout_medium: "mobile money" | "orange money"
      purchase_status:
        | "pending"
        | "paid"
        | "completed"
        | "cancelled"
        | "awaiting_payment"
        | "pending_inspection"
      rental_review_status: "pending" | "approved" | "rejected"
      rental_status: "pending" | "active" | "completed" | "cancelled"
      repair_status:
        | "open"
        | "assigned"
        | "in_progress"
        | "completed"
        | "beyond_repair"
        | "cancelled"
      repairer_application_status: "pending" | "approved" | "rejected"
      storage_drive_type: "HDD" | "SSD" | "NVMe"
      support_ticket_kind: "support" | "dispute"
      support_ticket_status: "open" | "in_progress" | "resolved" | "closed"
      user_role: "user" | "repairer" | "admin" | "super-admin"
      wallet_txn_status: "pending" | "posted" | "reversed"
      wallet_txn_type:
        | "payment_credit"
        | "commission_credit"
        | "pending_to_available"
        | "withdrawal_reservation"
        | "withdrawal_success"
        | "withdrawal_failed"
        | "refund"
        | "adjustment"
      withdrawal_status:
        | "pending"
        | "awaiting_funds"
        | "processing"
        | "successful"
        | "failed"
        | "cancelled"
    }
    CompositeTypes: {
      [_ in never]: never
    }
  }
}

type DatabaseWithoutInternals = Omit<Database, "__InternalSupabase">

type DefaultSchema = DatabaseWithoutInternals[Extract<keyof Database, "public">]

export type Tables<
  DefaultSchemaTableNameOrOptions extends
    | keyof (DefaultSchema["Tables"] & DefaultSchema["Views"])
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends (DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof (DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"] &
        DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Views"])
    : never) = never,
> = DefaultSchemaTableNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? (DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"] &
      DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Views"])[TableName] extends {
      Row: infer R
    }
    ? R
    : never
  : DefaultSchemaTableNameOrOptions extends keyof (DefaultSchema["Tables"] &
        DefaultSchema["Views"])
    ? (DefaultSchema["Tables"] &
        DefaultSchema["Views"])[DefaultSchemaTableNameOrOptions] extends {
        Row: infer R
      }
      ? R
      : never
    : never

export type TablesInsert<
  DefaultSchemaTableNameOrOptions extends
    | keyof DefaultSchema["Tables"]
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends (DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"]
    : never) = never,
> = DefaultSchemaTableNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"][TableName] extends {
      Insert: infer I
    }
    ? I
    : never
  : DefaultSchemaTableNameOrOptions extends keyof DefaultSchema["Tables"]
    ? DefaultSchema["Tables"][DefaultSchemaTableNameOrOptions] extends {
        Insert: infer I
      }
      ? I
      : never
    : never

export type TablesUpdate<
  DefaultSchemaTableNameOrOptions extends
    | keyof DefaultSchema["Tables"]
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends (DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"]
    : never) = never,
> = DefaultSchemaTableNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"][TableName] extends {
      Update: infer U
    }
    ? U
    : never
  : DefaultSchemaTableNameOrOptions extends keyof DefaultSchema["Tables"]
    ? DefaultSchema["Tables"][DefaultSchemaTableNameOrOptions] extends {
        Update: infer U
      }
      ? U
      : never
    : never

export type Enums<
  DefaultSchemaEnumNameOrOptions extends
    | keyof DefaultSchema["Enums"]
    | { schema: keyof DatabaseWithoutInternals },
  EnumName extends (DefaultSchemaEnumNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaEnumNameOrOptions["schema"]]["Enums"]
    : never) = never,
> = DefaultSchemaEnumNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[DefaultSchemaEnumNameOrOptions["schema"]]["Enums"][EnumName]
  : DefaultSchemaEnumNameOrOptions extends keyof DefaultSchema["Enums"]
    ? DefaultSchema["Enums"][DefaultSchemaEnumNameOrOptions]
    : never

export type CompositeTypes<
  PublicCompositeTypeNameOrOptions extends
    | keyof DefaultSchema["CompositeTypes"]
    | { schema: keyof DatabaseWithoutInternals },
  CompositeTypeName extends (PublicCompositeTypeNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[PublicCompositeTypeNameOrOptions["schema"]]["CompositeTypes"]
    : never) = never,
> = PublicCompositeTypeNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[PublicCompositeTypeNameOrOptions["schema"]]["CompositeTypes"][CompositeTypeName]
  : PublicCompositeTypeNameOrOptions extends keyof DefaultSchema["CompositeTypes"]
    ? DefaultSchema["CompositeTypes"][PublicCompositeTypeNameOrOptions]
    : never

export const Constants = {
  graphql_public: {
    Enums: {},
  },
  public: {
    Enums: {
      call_status: ["initiated", "accepted", "completed", "cancelled"],
      inspection_status: ["pending_inspection", "approved", "rejected"],
      kyc_status: ["pending", "approved", "rejected"],
      laptop_condition: ["new", "used"],
      payment_method: ["OM", "MoMo", "cash"],
      payment_status: [
        "created",
        "pending",
        "successful",
        "failed",
        "expired",
        "cancelled",
      ],
      payout_medium: ["mobile money", "orange money"],
      purchase_status: [
        "pending",
        "paid",
        "completed",
        "cancelled",
        "awaiting_payment",
        "pending_inspection",
      ],
      rental_review_status: ["pending", "approved", "rejected"],
      rental_status: ["pending", "active", "completed", "cancelled"],
      repair_status: [
        "open",
        "assigned",
        "in_progress",
        "completed",
        "beyond_repair",
        "cancelled",
      ],
      repairer_application_status: ["pending", "approved", "rejected"],
      storage_drive_type: ["HDD", "SSD", "NVMe"],
      support_ticket_kind: ["support", "dispute"],
      support_ticket_status: ["open", "in_progress", "resolved", "closed"],
      user_role: ["user", "repairer", "admin", "super-admin"],
      wallet_txn_status: ["pending", "posted", "reversed"],
      wallet_txn_type: [
        "payment_credit",
        "commission_credit",
        "pending_to_available",
        "withdrawal_reservation",
        "withdrawal_success",
        "withdrawal_failed",
        "refund",
        "adjustment",
      ],
      withdrawal_status: [
        "pending",
        "awaiting_funds",
        "processing",
        "successful",
        "failed",
        "cancelled",
      ],
    },
  },
} as const
